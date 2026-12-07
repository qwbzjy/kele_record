import Foundation
import Combine

/// 本地数据源：整个 BackupData 以 JSON 文件保存在 Documents/data.json。
/// 变更后 300ms 防抖落盘，写临时文件后原子替换，并保留上一版 .bak。
@MainActor
final class RecordStore: ObservableObject {
    static let shared = RecordStore()

    @Published private(set) var data: BackupData
    @Published private(set) var lastError: String?

    /// 每次本地写入后回调（用于触发云同步）。
    var onChange: (@MainActor () -> Void)?

    /// 只读设备上尝试写入时回调。
    var onReadOnlyBlocked: (@MainActor () -> Void)?

    private let fileURL: URL
    private let backupURL: URL
    private let tempURL: URL
    private var saveTask: Task<Void, Never>?

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        fileURL = documents.appendingPathComponent("data.json")
        backupURL = documents.appendingPathComponent("data.json.bak")
        tempURL = documents.appendingPathComponent("data.json.tmp")
        data = BackupData()
        load()
    }

    // MARK: - 读取

    private func load() {
        let fileManager = FileManager.default
        for url in [fileURL, backupURL] {
            guard fileManager.fileExists(atPath: url.path),
                  let raw = try? Data(contentsOf: url),
                  let decoded = try? BackupJSON.decoder.decode(BackupData.self, from: raw),
                  decoded.version <= 1
            else { continue }
            data = decoded
            return
        }
        var empty = BackupData()
        empty.exportedAt = BackupData.timestamp()
        data = empty
    }

    var recordCount: Int { data.recordCount }

    var dataFileSize: Int64 {
        let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        return (attributes?[.size] as? NSNumber)?.int64Value ?? 0
    }

    // MARK: - 修改

    func mutate(_ block: (inout BackupData) -> Void) {
        guard SyncSettings.shared.config.isPrimary else {
            onReadOnlyBlocked?()
            return
        }
        block(&data)
        data.exportedAt = BackupData.timestamp()
        scheduleSave()
        onChange?()
    }

    func nextID<T: Entity>(_ keyPath: KeyPath<BackupData, [T]>) -> Int64 {
        (data[keyPath: keyPath].map(\.id).max() ?? 0) + 1
    }

    /// 新增（id == 0 时分配自增 id）或按 id 覆盖。
    func upsert<T: Entity>(_ item: T, in keyPath: WritableKeyPath<BackupData, [T]>) {
        var copy = item
        if copy.id == 0 {
            copy.id = nextID(keyPath)
        }
        mutate { data in
            var list = data[keyPath: keyPath]
            if let index = list.firstIndex(where: { $0.id == copy.id }) {
                list[index] = copy
            } else {
                list.append(copy)
            }
            data[keyPath: keyPath] = list
        }
    }

    func delete<T: Entity>(_ item: T, from keyPath: WritableKeyPath<BackupData, [T]>) {
        mutate { data in
            data[keyPath: keyPath].removeAll { $0.id == item.id }
        }
    }

    /// 导入 / 云端恢复 / 清空：立即落盘，不走防抖。
    func replace(with newData: BackupData) throws {
        var copy = newData
        copy.version = 1
        if copy.exportedAt == 0 { copy.exportedAt = BackupData.timestamp() }
        data = copy
        try writeNow()
    }

    /// 进入后台或需要立刻收尾时调用。
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        do {
            try writeNow()
        } catch {
            lastError = "保存失败：\(error.localizedDescription)"
        }
    }

    // MARK: - 落盘

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    private func writeNow() throws {
        let encoded = try BackupJSON.encoder(pretty: true).encode(data)
        try encoded.write(to: tempURL, options: .atomic)

        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: fileURL.path) {
            try? fileManager.removeItem(at: backupURL)
            try? fileManager.moveItem(at: fileURL, to: backupURL)
        }
        try fileManager.moveItem(at: tempURL, to: fileURL)
        lastError = nil
    }
}
