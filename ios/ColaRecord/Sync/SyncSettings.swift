import Foundation
import UIKit

struct SyncConfig: Equatable {
    var enabled: Bool
    var baseUrl: String
    var token: String
    var deviceId: String
    var deviceName: String
    var wifiOnly: Bool
    var isPrimary: Bool
    var generation: Int
    var lastRevision: Int?
    var lastSuccessAt: Int64
    var lastError: String?
    var authError: Bool
    var conflict: Bool
    var conflictDevice: String
    var conflictRevision: Int

    var configured: Bool { !baseUrl.isEmpty && !token.isEmpty }
    var dirty: Bool { generation > 0 }
}

@MainActor
final class SyncSettings: ObservableObject {
    static let shared = SyncSettings()

    @Published private(set) var config: SyncConfig

    private let defaults = UserDefaults.standard

    private enum Key {
        static let enabled = "sync_enabled"
        static let baseUrl = "sync_base_url"
        static let token = "sync_token"
        static let deviceId = "sync_device_id"
        static let deviceName = "sync_device_name"
        static let wifiOnly = "sync_wifi_only"
        static let isPrimary = "sync_is_primary"
        static let generation = "sync_generation"
        static let lastRevision = "sync_last_revision"
        static let lastSuccessAt = "sync_last_success_at"
        static let lastError = "sync_last_error"
        static let authError = "sync_auth_error"
        static let conflict = "sync_conflict"
        static let conflictDevice = "sync_conflict_device"
        static let conflictRevision = "sync_conflict_revision"
    }

    private init() {
        let defaults = UserDefaults.standard
        let deviceId: String
        if let existing = defaults.string(forKey: Key.deviceId), !existing.isEmpty {
            deviceId = existing
        } else {
            deviceId = UUID().uuidString.lowercased()
            defaults.set(deviceId, forKey: Key.deviceId)
        }

        let hasRevision = defaults.object(forKey: Key.lastRevision) != nil
        let storedRevision = defaults.integer(forKey: Key.lastRevision)

        config = SyncConfig(
            enabled: defaults.bool(forKey: Key.enabled),
            baseUrl: defaults.string(forKey: Key.baseUrl) ?? "",
            token: defaults.string(forKey: Key.token) ?? "",
            deviceId: deviceId,
            deviceName: defaults.string(forKey: Key.deviceName) ?? UIDevice.current.name,
            wifiOnly: defaults.object(forKey: Key.wifiOnly) == nil
                ? true
                : defaults.bool(forKey: Key.wifiOnly),
            isPrimary: defaults.object(forKey: Key.isPrimary) == nil
                ? true
                : defaults.bool(forKey: Key.isPrimary),
            generation: defaults.integer(forKey: Key.generation),
            lastRevision: hasRevision && storedRevision >= 0 ? storedRevision : nil,
            lastSuccessAt: Int64(defaults.double(forKey: Key.lastSuccessAt)),
            lastError: defaults.string(forKey: Key.lastError),
            authError: defaults.bool(forKey: Key.authError),
            conflict: defaults.bool(forKey: Key.conflict),
            conflictDevice: defaults.string(forKey: Key.conflictDevice) ?? "",
            conflictRevision: defaults.integer(forKey: Key.conflictRevision)
        )
    }

    func snapshot() -> SyncConfig { config }

    func updateConfig(
        enabled: Bool,
        baseUrl: String,
        token: String,
        deviceName: String,
        wifiOnly: Bool,
        isPrimary: Bool
    ) {
        let normalized = Self.normalize(baseUrl)
        let urlChanged = normalized != config.baseUrl
        let tokenChanged = token != config.token

        config.enabled = enabled
        config.baseUrl = normalized
        config.token = token
        config.deviceName = deviceName
        config.wifiOnly = wifiOnly
        config.isPrimary = isPrimary

        if urlChanged {
            config.lastRevision = nil
            config.conflict = false
            config.conflictDevice = ""
            config.conflictRevision = 0
        }
        if tokenChanged {
            config.authError = false
        }
        persist()
    }

    func setPrimary(_ value: Bool) {
        config.isPrimary = value
        persist()
    }

    func setEnabled(_ value: Bool) {
        config.enabled = value
        persist()
    }

    func markDirty() {
        config.generation += 1
        persist()
    }

    func markSynced(revision: Int, startGeneration: Int) {
        config.lastRevision = revision
        config.lastSuccessAt = BackupData.timestamp()
        config.lastError = nil
        config.authError = false
        config.conflict = false
        config.conflictDevice = ""
        config.conflictRevision = 0
        if config.generation == startGeneration {
            config.generation = 0
        }
        persist()
    }

    func clearDirty() {
        config.generation = 0
        persist()
    }

    func markRestored(revision: Int) {
        config.lastRevision = revision
        config.lastSuccessAt = BackupData.timestamp()
        config.generation = 0
        config.conflict = false
        config.conflictDevice = ""
        config.conflictRevision = 0
        config.lastError = nil
        config.authError = false
        persist()
    }

    func markConflict(device: String, revision: Int) {
        config.conflict = true
        config.conflictDevice = device
        config.conflictRevision = revision
        config.lastError = "云端数据冲突，请先选择「从云端恢复」或「以本机覆盖云端」"
        persist()
    }

    func markError(_ message: String) {
        config.lastError = message
        persist()
    }

    func setAuthError(_ value: Bool) {
        config.authError = value
        if value {
            config.lastError = "Token 不正确，自动上传已暂停"
        }
        persist()
    }

    func clearConflict() {
        config.conflict = false
        config.conflictDevice = ""
        config.conflictRevision = 0
        persist()
    }

    private func persist() {
        defaults.set(config.enabled, forKey: Key.enabled)
        defaults.set(config.baseUrl, forKey: Key.baseUrl)
        defaults.set(config.token, forKey: Key.token)
        defaults.set(config.deviceName, forKey: Key.deviceName)
        defaults.set(config.wifiOnly, forKey: Key.wifiOnly)
        defaults.set(config.isPrimary, forKey: Key.isPrimary)
        defaults.set(config.generation, forKey: Key.generation)
        defaults.set(config.lastRevision ?? -1, forKey: Key.lastRevision)
        defaults.set(Double(config.lastSuccessAt), forKey: Key.lastSuccessAt)
        defaults.set(config.lastError, forKey: Key.lastError)
        defaults.set(config.authError, forKey: Key.authError)
        defaults.set(config.conflict, forKey: Key.conflict)
        defaults.set(config.conflictDevice, forKey: Key.conflictDevice)
        defaults.set(config.conflictRevision, forKey: Key.conflictRevision)
    }

    nonisolated static func normalize(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "" }
        if !value.hasPrefix("http://") && !value.hasPrefix("https://") {
            value = "http://" + value
        }
        while value.hasSuffix("/") {
            value.removeLast()
        }
        return value
    }
}
