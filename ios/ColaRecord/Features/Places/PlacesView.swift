import SwiftUI

private let placeCategories = ["公园", "商场", "游乐场", "水族馆", "图书馆", "亲子乐园", "农场", "其他"]

private struct PlaceTarget: Identifiable {
    let id = UUID()
    let place: Place?
}

/// 周边游玩地：手动录入的地点库，外出活动可直接选用。
struct PlacesView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var category = "全部"
    @State private var target: PlaceTarget?
    @State private var deleting: Place?

    private var places: [Place] { store.data.sortedPlaces }

    private var filtered: [Place] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return places.filter { place in
            guard category == "全部" || place.category == category else { return false }
            guard !q.isEmpty else { return true }
            return place.name.localizedCaseInsensitiveContains(q)
                || place.address.localizedCaseInsensitiveContains(q)
                || place.note.localizedCaseInsensitiveContains(q)
                || place.facilities.localizedCaseInsensitiveContains(q)
                || place.ageRange.localizedCaseInsensitiveContains(q)
        }
    }

    private func writable() -> Bool {
        if SyncSettings.shared.config.isPrimary { return true }
        app.show("本机为只读设备，请在主设备上录入")
        return false
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        subtitle
                        searchField
                        filterRow
                        if filtered.isEmpty {
                            EmptyHint(
                                places.isEmpty
                                    ? "还没有录入游玩地。点右下角按钮添加第一个。"
                                    : "没有符合条件的游玩地"
                            )
                        } else {
                            ForEach(filtered) { place in
                                PlaceCard(
                                    place: place,
                                    onEdit: {
                                        guard writable() else { return }
                                        target = PlaceTarget(place: place)
                                    },
                                    onDelete: {
                                        guard writable() else { return }
                                        deleting = place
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
                    target = PlaceTarget(place: nil)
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
            .navigationTitle("周边游玩地")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .sheet(item: $target) { item in
            PlaceSheet(place: item.place) { target = nil }
                .environmentObject(store)
                .environmentObject(app)
        }
        .alert("删除游玩地", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let deleting { store.delete(deleting, from: \.places) }
                deleting = nil
            }
            Button("取消", role: .cancel) { deleting = nil }
        } message: {
            Text("确定删除「\(deleting.map { $0.name.isEmpty ? "未命名地点" : $0.name } ?? "")」吗？")
        }
    }

    private var subtitle: some View {
        Text(
            places.isEmpty
                ? "手动录入带宝宝常去或想去的地方，记录时可直接选用"
                : "共 \(places.count) 个地点，录入外出活动时可一键选用"
        )
        .font(.caption)
        .foregroundStyle(Theme.onSurfaceVariant)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("搜索名称、地址、设施", text: $query)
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
                ForEach(["全部"] + placeCategories, id: \.self) { option in
                    Button(option) { category = option }
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            category == option ? Theme.primaryContainer : Theme.background,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().stroke(
                                category == option ? Theme.primary : Color.black.opacity(0.12),
                                lineWidth: 1
                            )
                        )
                        .foregroundStyle(category == option ? Theme.primary : Color.primary)
                        .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct PlaceCard: View {
    let place: Place
    let onEdit: () -> Void
    let onDelete: () -> Void

    private var extra: String {
        [place.openHours.isEmpty ? "" : "开放 \(place.openHours)", place.facilities, place.note]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onEdit) {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.primary)
                    Text(place.name.isEmpty ? "未命名地点" : place.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if place.rating > 0 {
                        Text(String(repeating: "★", count: place.rating) + String(repeating: "☆", count: 5 - place.rating))
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiary)
                    }
                }
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if !place.category.isEmpty { Tag(place.category) }
                    if !place.distance.isEmpty {
                        Tag("🚗 \(place.distance)", background: Color.black.opacity(0.05), foreground: .secondary)
                    }
                    if !place.ageRange.isEmpty {
                        Tag("👶 \(place.ageRange)", background: Color.black.opacity(0.05), foreground: .secondary)
                    }
                    if !place.fee.isEmpty {
                        Tag("💰 \(place.fee)", background: Color.black.opacity(0.05), foreground: .secondary)
                    }
                }
            }

            if !place.address.isEmpty {
                Text(place.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if !extra.isEmpty {
                Text(extra)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if !place.photoList.isEmpty {
                PhotoThumbs(names: place.photoList, size: 44)
            }

            HStack(spacing: 4) {
                Spacer(minLength: 0)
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

private struct PlaceSheet: View {
    let place: Place?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Place
    @State private var error = ""

    init(place: Place?, onClose: @escaping () -> Void) {
        self.place = place
        self.onClose = onClose
        _draft = State(initialValue: place ?? Place())
    }

    var body: some View {
        FormSheet(
            title: place == nil ? "📍 添加游玩地" : "📍 编辑游玩地",
            onDelete: place == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TextFieldRow("地点名称", $draft.name, placeholder: "如：XX 公园、XX 亲子乐园")
            ChoiceChips("地点类型", placeCategories, $draft.category)
            ScoreRow("推荐指数", ["1", "2", "3", "4", "5"], $draft.rating)
            TextFieldRow("地址 / 大致位置", $draft.address, placeholder: "如：XX 区 XX 路，XX 地铁站旁")
            TextFieldRow("距离 / 车程", $draft.distance, placeholder: "如：3 公里、开车 20 分钟")
            TextFieldRow("适合年龄", $draft.ageRange, placeholder: "如：2-6 岁")
            TextFieldRow("门票 / 消费", $draft.fee, placeholder: "如：免费、成人 60 元")
            TextFieldRow("开放时间", $draft.openHours, placeholder: "如：9:00-17:00，周一闭馆")
            TextFieldRow(
                "设施",
                $draft.facilities,
                placeholder: "如：母婴室、停车场、餐厅、沙池（逗号分隔）"
            )
            Text("照片")
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow(
                "备注",
                $draft.note,
                minLines: 2,
                placeholder: "如：滑梯很适合宝宝、周末人多、停车方便"
            )

            if !error.isEmpty {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Theme.error)
            }
        }
    }

    private func save() {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            error = "请先填写地点名称"
            return
        }
        var item = draft
        item.name = name
        if place == nil && item.createdAt == 0 {
            item.createdAt = BackupData.timestamp()
        }
        store.upsert(item, in: \.places)
        onClose()
    }

    private func delete() {
        if let place { store.delete(place, from: \.places) }
        onClose()
    }
}