import SwiftUI

private struct CategoryTarget: Identifiable {
    let id = UUID()
    let category: MedCategory?
}

struct MedsView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @State private var target: CategoryTarget?

    private var data: BackupData { store.data }
    private var date: String { app.selectedDate }

    private var totalSlots: Int {
        data.activeMedCategories.reduce(0) { $0 + $1.slots.count }
    }

    private var doneSlots: Int {
        data.medLogs(on: date).count
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    if data.medCategories.isEmpty {
                        emptyCard
                    } else {
                        ForEach(data.medCategories.sorted { $0.id < $1.id }) { category in
                            categoryCard(category)
                        }
                    }
                    Color.clear.frame(height: 72)
                }
                .padding(16)
            }
            .background(Theme.background.ignoresSafeArea())

            Button {
                guard writable() else { return }
                target = CategoryTarget(category: nil)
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
            MedCategorySheet(category: item.category) { target = nil }
                .environmentObject(store)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("药物 / 营养品")
                .font(.title2.weight(.bold))
            Text("按类别管理，如「益生菌：每天 2 次，08:00 / 20:00」")
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
            DateNavBar(date: date) { app.selectedDate = $0 }
            Text(
                totalSlots == 0
                    ? "在下方添加正在吃的药物类别，今日页会出现打卡项。"
                    : "这一天已完成 \(min(doneSlots, totalSlots))/\(totalSlots) 次"
            )
            .font(.caption)
            .foregroundStyle(Theme.primary)
        }
    }

    private var emptyCard: some View {
        SectionCard(emoji: "💊", title: "还没有药物记录") {
            VStack(alignment: .leading, spacing: 6) {
                Text("· 益生菌：每天 2 次，08:00 / 20:00，1 袋")
                Text("· 维生素D：每天 1 次，09:00，1 滴")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private func categoryCard(_ category: MedCategory) -> some View {
        SectionCard(
            emoji: "💊",
            title: category.name,
            subtitle: category.dosage.isEmpty ? nil : category.dosage,
            actionText: "编辑",
            onAction: {
                guard writable() else { return }
                target = CategoryTarget(category: category)
            }
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Tag(
                        category.active ? "正在吃" : "已停用",
                        background: category.active ? Theme.primaryContainer : Color.black.opacity(0.06),
                        foreground: category.active ? Theme.primary : .secondary
                    )
                    if category.active, !category.slots.isEmpty {
                        Text("每天 \(category.slots.count) 次：\(category.slots.joined(separator: "、"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if category.active {
                        Text("未设置服用时间")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                if category.active, !category.slots.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(category.slots, id: \.self) { slot in
                                let log = data.medLog(categoryId: category.id, date: date, slot: slot)
                                Button {
                                    toggle(category: category, slot: slot)
                                } label: {
                                    Text(log == nil ? slot : "\(slot) ✓ \(log?.takenAt ?? "")")
                                        .font(.caption)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(
                                            log == nil ? Theme.background : Theme.primaryContainer,
                                            in: Capsule()
                                        )
                                        .overlay(
                                            Capsule().stroke(
                                                log == nil ? Color.black.opacity(0.12) : Theme.primary,
                                                lineWidth: 1
                                            )
                                        )
                                        .foregroundStyle(log == nil ? Color.primary : Theme.primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !category.note.isEmpty {
                    Text(category.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func writable() -> Bool {
        if SyncSettings.shared.config.isPrimary { return true }
        app.show("本机为只读设备，请在主设备上录入")
        return false
    }

    private func toggle(category: MedCategory, slot: String) {
        guard writable() else { return }
        if let existing = data.medLog(categoryId: category.id, date: date, slot: slot) {
            store.delete(existing, from: \.medLogs)
            return
        }
        var log = MedLog()
        log.categoryId = category.id
        log.date = date
        log.slot = slot
        log.takenAt = DateUtils.nowTime()
        store.upsert(log, in: \.medLogs)
    }
}

private struct MedCategorySheet: View {
    let category: MedCategory?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: MedCategory
    @State private var times: [String]

    init(category: MedCategory?, onClose: @escaping () -> Void) {
        self.category = category
        self.onClose = onClose
        var initial = category ?? MedCategory()
        if category == nil {
            initial.timesPerDay = 1
            initial.plannedTimes = "08:00"
        }
        _draft = State(initialValue: initial)
        _times = State(initialValue: initial.slots.isEmpty ? ["08:00"] : initial.slots)
    }

    var body: some View {
        FormSheet(
            title: category == nil ? "💊 添加药物" : "💊 编辑药物",
            onDelete: category == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TextFieldRow(
                "名称 / 类别",
                $draft.name,
                placeholder: "如：益生菌、维生素D、退烧药"
            )
            Text("每天 \(times.count) 次")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.primary)

            ForEach(times.indices, id: \.self) { index in
                HStack(alignment: .bottom, spacing: 8) {
                    TimeField("第 \(index + 1) 次时间", Binding(
                        get: { times.indices.contains(index) ? times[index] : "" },
                        set: { if times.indices.contains(index) { times[index] = $0 } }
                    ))
                    if times.count > 1 {
                        Button("移除") {
                            if times.indices.contains(index) { times.remove(at: index) }
                        }
                        .font(.caption)
                        .foregroundStyle(Theme.error)
                        .padding(.bottom, 12)
                    }
                }
            }

            Button {
                times.append("12:00")
            } label: {
                Label("添加一次", systemImage: "plus.circle")
                    .font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.primary)

            TextFieldRow(
                "剂量说明",
                $draft.dosage,
                placeholder: "如：1 袋 / 1 粒，饭后吃"
            )
            LabeledSwitch("正在吃（启用每日打卡）", $draft.active)
            TextFieldRow("备注", $draft.note)
        }
    }

    private func save() {
        var item = draft
        let cleanTimes = times.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        item.timesPerDay = cleanTimes.count
        item.plannedTimes = cleanTimes.joined(separator: ",")
        store.upsert(item, in: \.medCategories)
        onClose()
    }

    private func delete() {
        guard let category else { return }
        store.mutate { data in
            data.medCategories.removeAll { $0.id == category.id }
            data.medLogs.removeAll { $0.categoryId == category.id }
        }
        onClose()
    }
}
