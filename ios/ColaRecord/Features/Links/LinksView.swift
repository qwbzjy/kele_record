import SwiftUI
import UIKit

private let platformOptions = ["小红书", "抖音", "微信视频", "其他"]

private struct LinkTarget: Identifiable {
    let id = UUID()
    let link: LinkItem?
}

struct LinksView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @State private var query = ""
    @State private var platform = "全部"
    @State private var target: LinkTarget?
    @State private var deleting: LinkItem?

    private var links: [LinkItem] {
        store.data.links.sorted { $0.createdAt > $1.createdAt }
    }

    private var filtered: [LinkItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return links.filter { link in
            guard platform == "全部" || link.platform == platform else { return false }
            guard !q.isEmpty else { return true }
            return link.title.localizedCaseInsensitiveContains(q)
                || link.tags.localizedCaseInsensitiveContains(q)
                || link.note.localizedCaseInsensitiveContains(q)
                || link.url.localizedCaseInsensitiveContains(q)
        }
    }

    private var deleteTitle: String {
        guard let deleting else { return "" }
        return deleting.title.isEmpty ? deleting.url : deleting.title
    }

    private func writable() -> Bool {
        if SyncSettings.shared.config.isPrimary { return true }
        app.show("本机为只读设备，请在主设备上录入")
        return false
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    header
                    searchField
                    filterRow
                    if filtered.isEmpty {
                        EmptyHint(
                            links.isEmpty
                                ? "还没有收藏链接。点右下角按钮，粘贴分享内容即可自动提取标题。"
                                : "没有符合条件的链接"
                        )
                    } else {
                        ForEach(filtered) { link in
                            LinkCard(
                                link: link,
                                onOpen: { open(link.url) },
                                onEdit: {
                                    guard writable() else { return }
                                    target = LinkTarget(link: link)
                                },
                                onDelete: {
                                    guard writable() else { return }
                                    deleting = link
                                }
                            )
                        }
                    }
                    Color.clear.frame(height: 72)
                }
                .padding(16)
            }
            .background(Theme.background.ignoresSafeArea())

            Button {
                guard writable() else { return }
                target = LinkTarget(link: nil)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Theme.primary, in: Circle())
                    .shadow(color: Theme.primary.opacity(0.35), radius: 10, y: 4)
            }
            .padding(20)
        }
        .sheet(item: $target) { item in
            LinkSheet(link: item.link) { target = nil }
                .environmentObject(store)
                .environmentObject(app)
        }
        .alert("删除链接", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let deleting { store.delete(deleting, from: \.links) }
                deleting = nil
            }
            Button("取消", role: .cancel) { deleting = nil }
        } message: {
            Text("确定删除「\(deleteTitle)」吗？")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("资料库")
                .font(.title2.weight(.bold))
            Text("收藏小红书、抖音、微信视频里的育儿干货")
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("搜索标题、标签、备注", text: $query)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
    }

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["全部"] + platformOptions, id: \.self) { option in
                    Button(option) { platform = option }
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            platform == option ? Theme.primaryContainer : Theme.background,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().stroke(
                                platform == option ? Theme.primary : Color.black.opacity(0.12),
                                lineWidth: 1
                            )
                        )
                        .foregroundStyle(platform == option ? Theme.primary : Color.primary)
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func open(_ raw: String) {
        guard let url = URL(string: ShareParser.normalizeURL(raw)) else { return }
        UIApplication.shared.open(url) { ok in
            if !ok { app.show("没有找到可以打开该链接的应用") }
        }
    }
}

private struct LinkCard: View {
    let link: LinkItem
    let onOpen: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    private var tags: [String] {
        link.tags.split(whereSeparator: { $0 == "," || $0 == "，" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private var createdDate: String {
        let date = Date(timeIntervalSince1970: Double(link.createdAt) / 1000)
        return DateUtils.shortLabel(DateUtils.isoString(from: date))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onOpen) {
                Text(link.title.isEmpty ? link.url : link.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Tag(link.platform.isEmpty ? "其他" : link.platform)
                    ForEach(tags, id: \.self) { tag in
                        Tag("#\(tag)", background: Color.black.opacity(0.05), foreground: .secondary)
                    }
                    Text(createdDate)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if !link.note.isEmpty {
                Text(link.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            HStack(spacing: 4) {
                Text(link.url)
                    .font(.caption2)
                    .foregroundStyle(Theme.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onOpen) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 15))
                }
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 15))
                }
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.error)
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.primary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }
}

private struct LinkSheet: View {
    let link: LinkItem?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore

    @State private var shareText = ""
    @State private var url: String
    @State private var title: String
    @State private var platform: String
    @State private var tags: String
    @State private var note: String
    @State private var error = ""

    init(link: LinkItem?, onClose: @escaping () -> Void) {
        self.link = link
        self.onClose = onClose
        _url = State(initialValue: link?.url ?? "")
        _title = State(initialValue: link?.title ?? "")
        _platform = State(initialValue: link?.platform ?? "其他")
        _tags = State(initialValue: link?.tags ?? "")
        _note = State(initialValue: link?.note ?? "")
    }

    var body: some View {
        FormSheet(
            title: link == nil ? "📚 收藏链接" : "📚 编辑链接",
            onDelete: link == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            if link == nil {
                Text("把小红书 / 抖音 / 微信视频的分享内容整段粘贴进来，点「智能提取」自动识别标题、链接和平台。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextFieldRow(
                    "粘贴分享内容",
                    $shareText,
                    minLines: 3,
                    placeholder: "如：宝宝秋季辅食这样吃… https://xhslink.com/xxxx"
                )
                .onChange(of: shareText) { oldValue, newValue in
                    guard newValue.count - oldValue.count > 8, url.isEmpty else { return }
                    let parsed = ShareParser.parse(newValue)
                    if !parsed.url.isEmpty {
                        url = parsed.url
                        if title.isEmpty { title = parsed.title }
                        platform = parsed.platform
                    }
                }
                Button("智能提取标题和链接") {
                    let parsed = ShareParser.parse(shareText)
                    if parsed.url.isEmpty {
                        error = "没有识别到链接，请检查分享内容"
                    } else {
                        url = parsed.url
                        title = parsed.title
                        platform = parsed.platform
                        error = ""
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Theme.primary)
                .buttonStyle(.plain)
            }

            TextFieldRow("链接地址", $url, placeholder: "https://...")
            TextFieldRow("标题", $title, placeholder: "链接的标题或你起的名字")
            ChoiceChips("平台", platformOptions, $platform)
            TextFieldRow(
                "分类标签",
                $tags,
                placeholder: "如：辅食, 睡眠, 绘本（用逗号分隔）"
            )
            TextFieldRow("备注", $note, minLines: 2)

            if !error.isEmpty {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Theme.error)
            }
        }
    }

    private func save() {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            error = "请先填写链接地址"
            return
        }
        var item = link ?? LinkItem()
        item.url = ShareParser.normalizeURL(trimmed)
        item.title = title
        item.platform = platform.isEmpty ? "其他" : platform
        item.tags = tags
        item.note = note
        if link == nil {
            item.createdAt = BackupData.timestamp()
        }
        store.upsert(item, in: \.links)
        onClose()
    }

    private func delete() {
        if let link { store.delete(link, from: \.links) }
        onClose()
    }
}
