import Foundation
import Network

struct CloudDownload {
    let fileURL: URL
    let preview: BackupPreview
    let revision: Int
    let deviceName: String
    let imagesMissing: Int
}

enum UploadOutcome {
    case success(revision: Int, photos: Int)
    case failure(String)
}

@MainActor
final class SyncService: ObservableObject {
    static let shared = SyncService()

    @Published private(set) var phase: String?
    @Published private(set) var serverState: SyncState?
    @Published private(set) var busy = false

    private let settings = SyncSettings.shared
    private let monitor = NWPathMonitor()
    private var currentPath: NWPath?
    private var debounceTask: Task<Void, Never>?

    private init() {
        monitor.pathUpdateHandler = { path in
            Task { @MainActor in
                SyncService.shared.updatePath(path)
            }
        }
        monitor.start(queue: DispatchQueue(label: "cola.network-monitor"))
    }

    private func updatePath(_ path: NWPath) {
        currentPath = path
    }

    var config: SyncConfig { settings.config }

    // MARK: - 触发

    func onLocalChange() {
        guard settings.config.isPrimary else { return }
        settings.markDirty()
        scheduleAuto()
    }

    func scheduleAuto(delay: TimeInterval = 30) {
        let cfg = settings.config
        guard cfg.isPrimary, cfg.enabled, cfg.configured, !cfg.conflict, !cfg.authError else {
            return
        }
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            guard self.settings.config.dirty else { return }
            _ = await self.uploadNow(force: false, auto: true)
        }
    }

    func cancelScheduled() {
        debounceTask?.cancel()
        debounceTask = nil
    }

    func setPrimary(_ value: Bool) {
        settings.setPrimary(value)
        if !value {
            cancelScheduled()
            settings.setEnabled(false)
        }
    }

    // MARK: - 上传

    @discardableResult
    func uploadNow(force: Bool, auto: Bool = false) async -> UploadOutcome {
        let cfg = settings.config
        guard cfg.isPrimary else {
            return .failure("本机为只读设备，仅支持查看和从云端同步")
        }
        guard cfg.configured else {
            return .failure("请先填写服务器地址和 Token")
        }
        guard !busy else { return .failure("正在同步，请稍候") }
        if auto && cfg.wifiOnly && !isUnmetered() {
            settings.markError("等待 Wi-Fi")
            return .failure("等待 Wi-Fi")
        }

        let data = RecordStore.shared.data
        guard data.recordCount > 0 || force else {
            return .failure("本机没有可上传的记录")
        }

        busy = true
        defer {
            busy = false
            phase = nil
        }

        let startGeneration = cfg.generation
        let api = SyncAPI(baseUrl: cfg.baseUrl, token: cfg.token)

        do {
            phase = "检查云端版本"
            let state = try await api.state()
            serverState = state

            if !force, state.revision > 0, cfg.lastRevision != state.revision {
                settings.markConflict(device: state.deviceName, revision: state.revision)
                return .failure(SyncError.conflict(state).localizedDescription)
            }

            let baseRevision: Int
            if force {
                baseRevision = state.revision
            } else if state.revision == 0 {
                baseRevision = 0
            } else {
                baseRevision = cfg.lastRevision ?? state.revision
            }

            let serverImages = Set(state.images)
            var missing: [(name: String, data: Data)] = []
            for name in data.photoNames where !serverImages.contains(name) {
                let url = PhotoStore.shared.fileURL(named: name)
                guard let bytes = try? Data(contentsOf: url), !bytes.isEmpty else { continue }
                missing.append((name, bytes))
            }

            var uploadedPhotos = 0
            var index = 0
            while index < missing.count {
                let end = min(index + 10, missing.count)
                let batch = Array(missing[index..<end])
                phase = "上传照片 \(end)/\(missing.count)"
                let result = try await api.uploadImages(
                    batch,
                    deviceId: cfg.deviceId,
                    deviceName: cfg.deviceName
                )
                uploadedPhotos += result.accepted.count + result.skipped.count
                index = end
            }

            phase = "上传数据"
            let encoded = try BackupJSON.encoder(pretty: true).encode(data)
            let newState = try await api.uploadData(
                encoded,
                baseRevision: baseRevision,
                deviceId: cfg.deviceId,
                deviceName: cfg.deviceName
            )
            serverState = newState
            settings.markSynced(revision: newState.revision, startGeneration: startGeneration)

            if settings.config.dirty {
                scheduleAuto(delay: 5)
            }
            return .success(revision: newState.revision, photos: uploadedPhotos)
        } catch {
            return handle(error)
        }
    }

    private func handle(_ error: Error) -> UploadOutcome {
        guard let sync = error as? SyncError else {
            let message = error.localizedDescription
            settings.markError(message)
            return .failure(message)
        }
        switch sync {
        case .notPrimary(let name):
            settings.setPrimary(false)
            settings.setEnabled(false)
            let message = name.isEmpty
                ? "本机不是云端主设备，已切换为只读"
                : "云端主设备是「\(name)」，本机已切换为只读"
            settings.markError(message)
            return .failure(message)
        case .unauthorized:
            settings.setAuthError(true)
            return .failure(SyncError.unauthorized.localizedDescription)
        case .conflict(let state):
            if let state {
                settings.markConflict(device: state.deviceName, revision: state.revision)
            }
            return .failure(SyncError.conflict(state).localizedDescription)
        default:
            let message = sync.localizedDescription
            settings.markError(message)
            return .failure(message)
        }
    }

    // MARK: - 测试连接

    func testConnection() async throws -> SyncState {
        let cfg = settings.config
        guard cfg.configured else { throw SyncError.config }
        let api = SyncAPI(baseUrl: cfg.baseUrl, token: cfg.token)
        let state = try await api.state()
        serverState = state
        settings.setAuthError(false)
        if !state.primaryDeviceId.isEmpty, state.primaryDeviceId != cfg.deviceId {
            settings.setPrimary(false)
        }
        return state
    }

    // MARK: - 下载

    func downloadCloud() async throws -> CloudDownload {
        let cfg = settings.config
        guard cfg.configured else { throw SyncError.config }
        let api = SyncAPI(baseUrl: cfg.baseUrl, token: cfg.token)

        let state = try await api.state()
        serverState = state
        guard state.revision > 0 else { throw SyncError.notFound }

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = caches.appendingPathComponent("sync", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent(
            "cloud-r\(state.revision)-\(BackupData.timestamp()).zip"
        )

        let result: (revision: Int, imagesMissing: Int)
        do {
            result = try await api.downloadBackup(to: file)
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }

        let preview: BackupPreview
        do {
            preview = try BackupService.preview(url: file)
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }

        return CloudDownload(
            fileURL: file,
            preview: preview,
            revision: result.revision > 0 ? result.revision : state.revision,
            deviceName: state.deviceName.isEmpty ? "其他设备" : state.deviceName,
            imagesMissing: result.imagesMissing
        )
    }

    func onRestored(revision: Int) {
        cancelScheduled()
        settings.markRestored(revision: revision)
    }

    // MARK: - 网络

    private func isUnmetered() -> Bool {
        guard let path = currentPath else { return true }
        guard path.status == .satisfied else { return false }
        let wifi = path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet)
        return wifi && !path.isExpensive
    }
}
