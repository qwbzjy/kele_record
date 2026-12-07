import SwiftUI

struct CloudSyncSection: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @ObservedObject private var settings = SyncSettings.shared
    @ObservedObject private var sync = SyncService.shared

    @State private var isPrimary = true
    @State private var enabled = false
    @State private var url = ""
    @State private var token = ""
    @State private var deviceName = ""
    @State private var wifiOnly = true
    @State private var showToken = false
    @State private var showForceConfirm = false
    @State private var showRestoreConfirm = false
    @State private var pendingDownload: CloudDownload?
    @State private var restoring = false

    private var config: SyncConfig { settings.config }

    var body: some View {
        SectionCard(
            emoji: "☁️",
            title: "云端同步",
            subtitle: "自动上传到你的腾讯云服务器，手动从云端恢复"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("本机为主设备（允许录入和上传）", isOn: $isPrimary)
                    .font(.subheadline)
                    .tint(Theme.primary)

                if !config.isPrimary {
                    Text("本机为只读设备：可以查看记录、从云端恢复，但不能录入或上传。录入请使用主设备。")
                        .font(.caption)
                        .foregroundStyle(Theme.error)
                }

                Toggle("启用自动上传（记录变化后 30 秒上传）", isOn: $enabled)
                    .font(.subheadline)
                    .tint(Theme.primary)
                    .disabled(!isPrimary)

                FieldContainer(label: "服务器地址") {
                    TextField("http://公网IP 或 https://域名", text: $url)
                        .textFieldStyle(.plain)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }

                if url.lowercased().hasPrefix("http://") {
                    Text("⚠ 当前使用明文 HTTP，Token 和照片可能被网络窃听；建议后续配置域名 + HTTPS。")
                        .font(.caption2)
                        .foregroundStyle(Theme.error)
                }

                FieldContainer(label: "同步 Token") {
                    HStack {
                        Group {
                            if showToken {
                                TextField("服务器上生成的 Token", text: $token)
                            } else {
                                SecureField("服务器上生成的 Token", text: $token)
                            }
                        }
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                        Button {
                            showToken.toggle()
                        } label: {
                            Image(systemName: showToken ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                FieldContainer(label: "设备名（云端会显示是谁上传的）") {
                    TextField("如：爸爸的 iPhone", text: $deviceName)
                        .textFieldStyle(.plain)
                }

                Toggle("仅 Wi-Fi 上传（自动上传时）", isOn: $wifiOnly)
                    .font(.subheadline)
                    .tint(Theme.primary)

                HStack(spacing: 10) {
                    Button("保存设置") { save(showToast: true) }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)

                    Button("测试连接") {
                        save(showToast: false)
                        testConnection()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.primary)
                    .frame(maxWidth: .infinity)
                }

                HStack(spacing: 10) {
                    Button("立即上传") {
                        save(showToast: false)
                        startUpload(force: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.primary)
                    .frame(maxWidth: .infinity)
                    .disabled(!isPrimary || !config.configured)

                    Button("从云端恢复") {
                        save(showToast: false)
                        downloadCloud()
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
                    .disabled(!config.configured || restoring)
                }

                if let phase = sync.phase {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("\(phase)…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if restoring {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在恢复…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let error = config.lastError, !error.isEmpty {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(Theme.error)
                }

                if let state = sync.serverState {
                    Text("云端：revision \(state.revision) · 来源 \(state.deviceName.isEmpty ? "—" : state.deviceName) · \(state.recordCount) 条 · \(state.imageCount) 张照片")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                statusLines

                if config.conflict {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("检测到云端数据来自「\(config.conflictDevice.isEmpty ? "其他设备" : config.conflictDevice)」。自动上传已暂停，请选择：")
                            .font(.caption)
                            .foregroundStyle(Theme.error)
                        HStack(spacing: 10) {
                            Button("从云端恢复") { downloadCloud() }
                                .buttonStyle(.bordered)
                                .frame(maxWidth: .infinity)
                            Button("以本机覆盖云端") { showForceConfirm = true }
                                .buttonStyle(.borderedProminent)
                                .tint(Theme.error)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(10)
                    .background(Theme.error.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                }

                Text("说明：自动上传只写云端、不会动本机；从云端恢复是覆盖式，会替换本机全部记录和照片。建议只在一台手机上开启自动上传。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: loadFields)
        .onChange(of: config.isPrimary) { _, value in
            if isPrimary != value { isPrimary = value }
        }
        .alert("以本机覆盖云端？", isPresented: $showForceConfirm) {
            Button("覆盖云端", role: .destructive) { startUpload(force: true) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("云端的记录将被本机当前数据替换。若云端有另一台手机的新记录，这些记录会丢失（本机数据不受影响）。")
        }
        .alert("确认从云端恢复？", isPresented: $showRestoreConfirm) {
            Button("覆盖恢复", role: .destructive) {
                if let download = pendingDownload { applyRestore(download) }
            }
            Button("取消", role: .cancel) { pendingDownload = nil }
        } message: {
            Text(restoreMessage)
        }
    }

    private var statusLines: some View {
        VStack(alignment: .leading, spacing: 3) {
            if config.lastSuccessAt > 0 {
                InfoRow("上次同步", formattedTime(config.lastSuccessAt))
            }
            InfoRow("已同步版本", config.lastRevision.map { "revision \($0)" } ?? "—")
            if let state = sync.serverState, !state.primaryDeviceName.isEmpty {
                InfoRow("云端主设备", state.primaryDeviceName)
            } else if !config.isPrimary {
                InfoRow("云端主设备", "另一台设备")
            }
            InfoRow("本机设备 ID", config.deviceId)
        }
        .font(.caption2)
    }

    private var restoreMessage: String {
        guard let download = pendingDownload else { return "" }
        var lines: [String] = []
        lines.append("来源：云端（\(download.deviceName)）")
        lines.append("云端版本：revision \(download.revision)")
        lines.append("备份时间：\(formattedTime(download.preview.data.exportedAt))")
        lines.append("记录条数：\(download.preview.data.recordCount) 条")
        if download.preview.photoCount > 0 {
            lines.append("照片：\(download.preview.photoCount) 张")
        }
        if download.imagesMissing > 0 {
            lines.append("提示：有 \(download.imagesMissing) 张服务器缺失的照片，恢复后可能显示不出来")
        }
        lines.append("恢复会覆盖当前手机上的全部记录和照片，且无法撤销。")
        return lines.joined(separator: "\n")
    }

    // MARK: - 动作

    private func loadFields() {
        let cfg = config
        isPrimary = cfg.isPrimary
        enabled = cfg.enabled
        url = cfg.baseUrl
        token = cfg.token
        deviceName = cfg.deviceName
        wifiOnly = cfg.wifiOnly
    }

    @discardableResult
    private func save(showToast: Bool) -> SyncConfig {
        settings.updateConfig(
            enabled: isPrimary ? enabled : false,
            baseUrl: url,
            token: token,
            deviceName: deviceName,
            wifiOnly: wifiOnly,
            isPrimary: isPrimary
        )
        let cfg = settings.config
        if cfg.isPrimary && cfg.enabled && cfg.configured {
            sync.scheduleAuto(delay: 2)
        } else {
            sync.cancelScheduled()
        }
        if showToast {
            app.show(isPrimary ? "同步设置已保存" : "已保存，本机为只读设备")
        }
        return cfg
    }

    private func testConnection() {
        Task {
            do {
                let state = try await sync.testConnection()
                if !settings.config.isPrimary {
                    app.show("连接成功；云端主设备是「\(state.primaryDeviceName)」，本机已切换为只读")
                    isPrimary = false
                } else {
                    app.show("连接成功，云端 revision \(state.revision)")
                }
            } catch {
                app.show("连接失败：\(error.localizedDescription)")
            }
        }
    }

    private func startUpload(force: Bool) {
        guard settings.config.isPrimary else {
            app.show("本机为只读设备，不能上传")
            return
        }
        guard !settings.config.conflict || force else {
            app.show("云端数据冲突，请先选择「从云端恢复」或「以本机覆盖云端」")
            return
        }
        Task {
            let outcome = await sync.uploadNow(force: force)
            switch outcome {
            case .success(let revision, let photos):
                var text = "已上传 revision \(revision)"
                if photos > 0 { text += "，本次上传照片 \(photos) 张" }
                if settings.config.dirty { text += "；期间有新记录，稍后会继续同步" }
                app.show(text)
            case .failure(let message):
                app.show(message)
            }
        }
    }

    private func downloadCloud() {
        app.show("正在从云端下载…")
        Task {
            do {
                let download = try await sync.downloadCloud()
                pendingDownload = download
                showRestoreConfirm = true
            } catch {
                app.show("下载失败：\(error.localizedDescription)")
            }
        }
    }

    private func applyRestore(_ download: CloudDownload) {
        restoring = true
        Task {
            var staging: URL?
            do {
                staging = try await Task.detached(priority: .userInitiated) {
                    try BackupService.prepareRestore(from: download.fileURL, preview: download.preview)
                }.value
                let stage = staging
                try await MainActor.run {
                    try BackupService.applyRestore(download.preview, staging: stage)
                }
                sync.onRestored(revision: download.revision)
                try? FileManager.default.removeItem(at: download.fileURL)
                pendingDownload = nil
                restoring = false
                app.show("已从云端恢复，共 \(download.preview.data.recordCount) 条记录")
            } catch {
                BackupService.discard(staging)
                restoring = false
                app.show("恢复失败：\(error.localizedDescription)")
            }
        }
    }

    private func formattedTime(_ millis: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(millis) / 1000)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
