import SwiftUI
import UniformTypeIdentifiers
import UIKit

private struct SharedFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct SettingsView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @ObservedObject private var settings = SyncSettings.shared

    @State private var busy = false
    @State private var showImporter = false
    @State private var sharedFile: SharedFile?
    @State private var pendingPreview: BackupPreview?
    @State private var pendingURL: URL?
    @State private var showConfirmImport = false
    @State private var showClearConfirm = false
    @State private var showPlaces = false
    @State private var photoBytes: Int64 = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                backupCard
                CloudSyncSection()
                placesCard
                storageCard
                aboutCard
                tipsCard
                Color.clear.frame(height: 24)
            }
            .padding(16)
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear { photoBytes = PhotoStore.shared.totalBytes() }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.zip, .json, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { previewImport(url) }
            case .failure(let error):
                app.show("读取备份失败：\(error.localizedDescription)")
            }
        }
        .sheet(item: $sharedFile) { file in
            ShareSheet(items: [file.url])
        }
        .sheet(isPresented: $showPlaces) {
            PlacesView()
                .environmentObject(store)
                .environmentObject(app)
        }
        .alert("确认导入备份？", isPresented: $showConfirmImport) {
            Button("覆盖导入", role: .destructive) { applyImport() }
            Button("取消", role: .cancel) {
                pendingPreview = nil
                pendingURL = nil
            }
        } message: {
            Text(importMessage)
        }
        .alert("确认清空全部数据？", isPresented: $showClearConfirm) {
            Button("清空", role: .destructive) { clearAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会删除手机上所有记录和照片，且无法恢复。建议先导出备份。")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("我的")
                .font(.title2.weight(.bold))
            Text("备份、恢复与说明")
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
        }
    }

    private var backupCard: some View {
        SectionCard(emoji: "💾", title: "备份与恢复") {
            VStack(alignment: .leading, spacing: 12) {
                Text("导出的 zip 包含全部记录和照片，可以保存到「文件」、网盘或发给自己；导入会覆盖本机现有数据。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("导出备份（.zip）", action: exportBackup)
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.primary)
                    .disabled(busy)

                Button("导入备份") { showImporter = true }
                    .buttonStyle(.bordered)
                    .disabled(busy || !settings.config.isPrimary)

                if busy {
                    ProgressView()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var placesCard: some View {
        SectionCard(emoji: "🗺️", title: "周边游玩地") {
            VStack(alignment: .leading, spacing: 10) {
                Text("手动录入附近适合带宝宝去玩的地方：地址、距离、门票、设施和照片。录入外出活动时可直接选用。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("管理游玩地") { showPlaces = true }
                    .buttonStyle(.bordered)
            }
        }
    }

    private var storageCard: some View {
        SectionCard(emoji: "📦", title: "本机数据") {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow("照片占用", formattedBytes(photoBytes))
                InfoRow("数据大小", formattedBytes(store.dataFileSize))
                InfoRow("数据位置", "App 私有目录（卸载会删除）")
                Text("重要：卸载 App 或清除应用数据会删除本机记录，请定期导出备份。")
                    .font(.caption)
                    .foregroundStyle(Theme.error)
                Button("清空所有记录和照片") {
                    showClearConfirm = true
                }
                .buttonStyle(.bordered)
                .tint(Theme.error)
                .disabled(busy || !settings.config.isPrimary)

                if !settings.config.isPrimary {
                    Text("只读设备：导入和清空已禁用，只能从云端恢复。")
                        .font(.caption)
                        .foregroundStyle(Theme.error)
                }
            }
        }
    }

    private var aboutCard: some View {
        SectionCard(emoji: "ℹ️", title: "关于") {
            VStack(alignment: .leading, spacing: 6) {
                InfoRow("App", "可乐成长记")
                InfoRow("版本", "1.0")
                InfoRow("网络", "默认离线，可选云端同步")
                Text("记录与照片默认只保存在本机；开启云端同步后只与你填写的服务器通信。选照片使用系统相册选择器，不申请相册权限。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var tipsCard: some View {
        SectionCard(emoji: "📝", title: "使用小提示") {
            VStack(alignment: .leading, spacing: 6) {
                Text("· 顶部日期可以左右切换，适合补记前几天。")
                Text("· 情绪可以直接点表情打分，点「铅笔」写备注。")
                Text("· 药物按类别管理，每天按时间点打卡。")
                Text("· 照片会自动压缩到最长边 1600px，节省空间。")
                Text("· 资料库支持整段粘贴分享内容，自动提取标题。")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - 导出

    private func exportBackup() {
        let snapshot = store.data
        busy = true
        Task {
            do {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("可乐成长记备份_\(DateUtils.today).zip")
                let count = try await Task.detached(priority: .userInitiated) {
                    try BackupService.export(snapshot, to: url)
                }.value
                busy = false
                sharedFile = SharedFile(url: url)
                app.show("备份已导出，包含 \(count) 张照片")
            } catch {
                busy = false
                app.show("导出失败：\(error.localizedDescription)")
            }
        }
    }

    // MARK: - 导入

    private var importMessage: String {
        guard let preview = pendingPreview else { return "" }
        var lines: [String] = []
        lines.append("备份时间：\(formattedDate(preview.data.exportedAt))")
        lines.append("记录条数：\(preview.data.recordCount) 条")
        if preview.photoCount > 0 {
            lines.append("照片：\(preview.photoCount) 张")
        }
        lines.append("导入会覆盖当前手机上的全部记录和照片，且无法撤销。")
        return lines.joined(separator: "\n")
    }

    private func previewImport(_ url: URL) {
        busy = true
        Task {
            do {
                let preview = try await Task.detached(priority: .userInitiated) {
                    try BackupService.preview(url: url)
                }.value
                busy = false
                pendingPreview = preview
                pendingURL = url
                showConfirmImport = true
            } catch {
                busy = false
                app.show("读取备份失败：\(error.localizedDescription)")
            }
        }
    }

    private func applyImport() {
        guard let preview = pendingPreview, let url = pendingURL else { return }
        busy = true
        Task {
            var staging: URL?
            do {
                staging = try await Task.detached(priority: .userInitiated) {
                    try BackupService.prepareRestore(from: url, preview: preview)
                }.value
                let stage = staging
                try await MainActor.run {
                    try BackupService.applyRestore(preview, staging: stage)
                }
                photoBytes = PhotoStore.shared.totalBytes()
                busy = false
                pendingPreview = nil
                pendingURL = nil
                app.show("已恢复备份，共 \(preview.data.recordCount) 条记录")
            } catch {
                BackupService.discard(staging)
                busy = false
                app.show("导入失败：\(error.localizedDescription)")
            }
        }
    }

    private func clearAll() {
        do {
            var empty = BackupData()
            empty.exportedAt = BackupData.timestamp()
            try store.replace(with: empty)
            PhotoStore.shared.clearAll()
            photoBytes = 0
            app.show("已清空全部记录和照片")
        } catch {
            app.show("清空失败：\(error.localizedDescription)")
        }
    }

    // MARK: - 格式化

    private func formattedBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private func formattedDate(_ millis: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(millis) / 1000)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
