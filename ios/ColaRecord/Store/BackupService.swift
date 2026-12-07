import Foundation

struct BackupPreview {
    let data: BackupData
    let photoCount: Int
    let isZip: Bool
}

enum BackupError: LocalizedError {
    case versionTooNew
    case tooLarge
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .versionTooNew: return "备份版本过新，请升级 App"
        case .tooLarge: return "备份文件过大"
        case .invalid(let detail): return "备份内容不合法：\(detail)"
        }
    }
}

enum BackupService {
    static let maxJSONBytes = 20 * 1024 * 1024
    static let maxEntryBytes = 20 * 1024 * 1024
    static let maxTotalBytes = 2 * 1024 * 1024 * 1024
    static let maxEntries = 20_000

    // MARK: - 导出

    /// 写 zip：data.json + images/<name>。返回实际写入的照片数。
    static func export(_ data: BackupData, to url: URL) throws -> Int {
        let json = try BackupJSON.encoder(pretty: true).encode(data)
        var sources = [ZipSource(name: "data.json", data: json, compress: true)]
        var photoCount = 0

        let fileManager = FileManager.default
        for name in data.photoNames {
            let fileURL = PhotoStore.shared.fileURL(named: name)
            guard let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
                  let size = attributes[.size] as? NSNumber, size.int64Value > 0
            else { continue }
            sources.append(ZipSource(name: "images/\(name)", fileURL: fileURL, compress: false))
            photoCount += 1
        }

        try ZipWriter.write(sources, to: url)
        return photoCount
    }

    // MARK: - 预览

    static func preview(url: URL) throws -> BackupPreview {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        if isZip(url) {
            let reader = try ZipReader(url: url, maxTotalBytes: maxTotalBytes)
            let files = reader.files
            guard files.count <= maxEntries else { throw BackupError.tooLarge }
            guard let entry = files.first(where: { $0.name == "data.json" }) else {
                throw BackupError.invalid("缺少 data.json")
            }
            guard entry.uncompressedSize <= maxJSONBytes else { throw BackupError.tooLarge }
            let json = try reader.data(for: entry)
            let data = try decode(json)
            let photos = files.filter { $0.name.hasPrefix("images/") }.count
            return BackupPreview(data: data, photoCount: photos, isZip: true)
        }

        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
        guard size <= Int64(maxJSONBytes) else { throw BackupError.tooLarge }
        let raw = try Data(contentsOf: url)
        let data = try decode(raw)
        return BackupPreview(data: data, photoCount: 0, isZip: false)
    }

    private static func decode(_ raw: Data) throws -> BackupData {
        let decoded: BackupData
        do {
            decoded = try BackupJSON.decoder.decode(BackupData.self, from: raw)
        } catch {
            throw BackupError.invalid("JSON 无法解析")
        }
        guard decoded.version <= 1 else { throw BackupError.versionTooNew }
        return decoded
    }

    private static func isZip(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: 2)) ?? Data()
        return head.count == 2 && head[0] == 0x50 && head[1] == 0x4B
    }

    // MARK: - 恢复

    /// 把 zip 里的照片解压到临时目录。非 zip 返回 nil（JSON 导入不动照片）。
    static func prepareRestore(from url: URL, preview: BackupPreview) throws -> URL? {
        guard preview.isZip else { return nil }

        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let reader = try ZipReader(url: url, maxTotalBytes: maxTotalBytes)
        guard reader.files.count <= maxEntries else { throw BackupError.tooLarge }
        let images = reader.files.filter { $0.name.hasPrefix("images/") }

        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let staging = documents.appendingPathComponent(
            "restore_images_tmp-\(BackupData.timestamp())", isDirectory: true
        )
        try? FileManager.default.removeItem(at: staging)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)

        do {
            for entry in images {
                guard entry.uncompressedSize <= maxEntryBytes else { throw BackupError.tooLarge }
                let base = (entry.name as NSString).lastPathComponent
                guard PhotoName.isValid(base) else { continue }
                let payload = try reader.data(for: entry)
                try payload.write(to: staging.appendingPathComponent(base), options: .atomic)
            }
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
        return staging
    }

    @MainActor
    static func applyRestore(_ preview: BackupPreview, staging: URL?) throws {
        let store = RecordStore.shared
        try store.replace(with: preview.data)

        guard let staging else { return }

        let fileManager = FileManager.default
        let imagesDir = PhotoStore.shared.directory
        let documents = imagesDir.deletingLastPathComponent()
        let oldDir = documents.appendingPathComponent(
            "restore_old_images-\(BackupData.timestamp())", isDirectory: true
        )

        if fileManager.fileExists(atPath: imagesDir.path) {
            try? fileManager.removeItem(at: oldDir)
            try fileManager.moveItem(at: imagesDir, to: oldDir)
        }
        do {
            try fileManager.moveItem(at: staging, to: imagesDir)
            try? fileManager.removeItem(at: oldDir)
            PhotoStore.shared.clearMemoryCache()
        } catch {
            if fileManager.fileExists(atPath: oldDir.path) {
                try? fileManager.moveItem(at: oldDir, to: imagesDir)
            }
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }

    static func discard(_ staging: URL?) {
        guard let staging else { return }
        try? FileManager.default.removeItem(at: staging)
    }
}
