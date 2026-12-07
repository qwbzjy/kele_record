import SwiftUI

private let qualityLabels = ["差", "一般", "好"]

enum TodaySheet: Identifiable {
    case night(NightSleep?)
    case nap(Nap?)
    case meal(MealType, Meal?)
    case poop(Poop?)
    case exercise(Exercise?)
    case bath(Bath?)
    case outing(Outing?)
    case mood(MoodPeriod, Mood?)
    case companion(Companionship?)
    case kindergarten(Kindergarten?)
    case game(Game?)
    case book(BookRecord?)

    var id: String {
        switch self {
        case .night(let item): return "night-\(item?.id ?? 0)"
        case .nap(let item): return "nap-\(item?.id ?? 0)"
        case .meal(let type, let item): return "meal-\(type.rawValue)-\(item?.id ?? 0)"
        case .poop(let item): return "poop-\(item?.id ?? 0)"
        case .exercise(let item): return "exercise-\(item?.id ?? 0)"
        case .bath(let item): return "bath-\(item?.id ?? 0)"
        case .outing(let item): return "outing-\(item?.id ?? 0)"
        case .mood(let period, let item): return "mood-\(period.rawValue)-\(item?.id ?? 0)"
        case .companion(let item): return "companion-\(item?.id ?? 0)"
        case .kindergarten(let item): return "kindergarten-\(item?.id ?? 0)"
        case .game(let item): return "game-\(item?.id ?? 0)"
        case .book(let item): return "book-\(item?.id ?? 0)"
        }
    }
}

struct TodaySheetView: View {
    let sheet: TodaySheet
    let date: String
    let onClose: () -> Void

    var body: some View {
        switch sheet {
        case .night(let item):
            NightSheet(date: date, existing: item, onClose: onClose)
        case .nap(let item):
            NapSheet(date: date, existing: item, onClose: onClose)
        case .meal(let type, let item):
            MealSheet(date: date, type: type, existing: item, onClose: onClose)
        case .poop(let item):
            PoopSheet(date: date, existing: item, onClose: onClose)
        case .exercise(let item):
            ExerciseSheet(date: date, existing: item, onClose: onClose)
        case .bath(let item):
            BathSheet(date: date, existing: item, onClose: onClose)
        case .outing(let item):
            OutingSheet(date: date, existing: item, onClose: onClose)
        case .mood(let period, let item):
            MoodSheet(date: date, period: period, existing: item, onClose: onClose)
        case .companion(let item):
            CompanionSheet(date: date, existing: item, onClose: onClose)
        case .kindergarten(let item):
            KindergartenSheet(date: date, existing: item, onClose: onClose)
        case .game(let item):
            GameSheet(date: date, existing: item, onClose: onClose)
        case .book(let item):
            BookSheet(date: date, existing: item, onClose: onClose)
        }
    }
}

// MARK: - 夜间睡眠

private struct NightSheet: View {
    let date: String
    let existing: NightSleep?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: NightSleep

    init(date: String, existing: NightSleep?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? NightSleep()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    private var minutesBinding: Binding<Int> {
        Binding(
            get: { draft.fallAsleepMinutes ?? 0 },
            set: { draft.fallAsleepMinutes = $0 == 0 ? nil : $0 }
        )
    }

    private var summary: String {
        let start = draft.sleepTime.isEmpty ? draft.bedtime : draft.sleepTime
        guard let total = DateUtils.durationMinutes(start: start, end: draft.morningWakeTime) else {
            return ""
        }
        var text = "在床时长约 \(DateUtils.durationText(total))"
        if let fall = draft.fallAsleepMinutes, fall > 0, fall < total {
            text += "，估算入睡后睡眠 \(DateUtils.durationText(total - fall))"
        }
        return text
    }

    var body: some View {
        FormSheet(
            title: "🌙 夜间睡眠",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TimeField("上床时间", $draft.bedtime)
            TimeField("实际入睡时间", $draft.sleepTime)
            NumberField("入睡时长", minutesBinding, suffix: "分钟")
            TimeField("早上醒来时间", $draft.morningWakeTime)
            NumberField("夜醒次数", $draft.wakeCount, suffix: "次")
            TextFieldRow(
                "夜醒时间点",
                $draft.wakeTimes,
                placeholder: "如 02:10, 04:30（多个用逗号分隔）"
            )
            TextFieldRow(
                "夜醒原因 / 情况",
                $draft.wakeReason,
                minLines: 2,
                placeholder: "如：要喝水、找妈妈、翻身醒来"
            )
            ScoreRow("睡眠质量", qualityLabels, $draft.quality)
            TextFieldRow("备注", $draft.note, minLines: 2)
            if !summary.isEmpty {
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(Theme.primary)
            }
        }
    }

    private func save() {
        store.upsert(draft, in: \.nightSleeps)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.nightSleeps) }
        onClose()
    }
}

// MARK: - 午睡

private struct NapSheet: View {
    let date: String
    let existing: Nap?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Nap

    init(date: String, existing: Nap?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Nap()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    private var minutesBinding: Binding<Int> {
        Binding(
            get: { draft.fallAsleepMinutes ?? 0 },
            set: { draft.fallAsleepMinutes = $0 == 0 ? nil : $0 }
        )
    }

    var body: some View {
        FormSheet(
            title: "😴 午睡",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TimeField("入睡时间", $draft.startTime)
            TimeField("醒来时间", $draft.endTime)
            NumberField("入睡时长", minutesBinding, suffix: "分钟")
            ScoreRow("睡眠质量", qualityLabels, $draft.quality)
            TextFieldRow("备注", $draft.note, minLines: 2)
            if let total = DateUtils.durationMinutes(start: draft.startTime, end: draft.endTime) {
                Text("午睡时长约 \(DateUtils.durationText(total))")
                    .font(.caption)
                    .foregroundStyle(Theme.primary)
            }
        }
    }

    private func save() {
        store.upsert(draft, in: \.naps)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.naps) }
        onClose()
    }
}

// MARK: - 三餐

private struct MealSheet: View {
    let date: String
    let type: MealType
    let existing: Meal?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Meal

    init(date: String, type: MealType, existing: Meal?, onClose: @escaping () -> Void) {
        self.date = date
        self.type = type
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Meal()
        if existing == nil {
            initial.date = date
            initial.type = type.rawValue
        }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "🍚 \(type.label)",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TimeField("吃饭时间", $draft.time)
            TextFieldRow(
                "吃了什么",
                $draft.food,
                minLines: 3,
                placeholder: "如：小米粥、鸡蛋、西兰花、半根香蕉"
            )
            ScoreRow("食量", mealAmountLabels, $draft.amount)
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        draft.type = type.rawValue
        store.upsert(draft, in: \.meals)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.meals) }
        onClose()
    }
}

private let mealAmountLabels = ["很少", "一般", "不错", "光盘"]

// MARK: - 排便

private struct PoopSheet: View {
    let date: String
    let existing: Poop?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Poop

    init(date: String, existing: Poop?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Poop()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "💩 拉臭臭",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TimeField("时间", $draft.time)
            ChoiceChips("性状", ["干硬", "成形软便", "稀糊", "水样"], $draft.shape)
            ChoiceChips("颜色", ["黄色", "黄绿色", "棕色", "黑色", "红色", "白色"], $draft.color)
            ScoreRow("量", ["少", "中", "多"], $draft.amount)
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.poops)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.poops) }
        onClose()
    }
}

// MARK: - 运动

private struct ExerciseSheet: View {
    let date: String
    let existing: Exercise?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Exercise

    init(date: String, existing: Exercise?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Exercise()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "🏃 运动",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TextFieldRow("运动类型", $draft.type, placeholder: "如：户外跑跳、骑车、球类、游泳")
            QuickChips(options: ["户外跑跳", "骑车", "球类", "游泳", "平衡车", "亲子早教"]) { draft.type = $0 }
            NumberField("时长", $draft.minutes, suffix: "分钟")
            ScoreRow("强度", ["轻", "中", "大"], $draft.intensity)
            TimeField("时间", $draft.time)
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.exercises)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.exercises) }
        onClose()
    }
}

// MARK: - 洗澡

private struct BathSheet: View {
    let date: String
    let existing: Bath?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Bath

    init(date: String, existing: Bath?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Bath()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "🛁 洗澡",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TimeField("洗澡时间", $draft.time)
            NumberField("时长", $draft.durationMinutes, suffix: "分钟")
            LabeledSwitch("今天洗头了", $draft.washedHair)
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.baths)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.baths) }
        onClose()
    }
}

// MARK: - 外出

private struct OutingSheet: View {
    let date: String
    let existing: Outing?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Outing

    init(date: String, existing: Outing?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Outing()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "📍 外出活动",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TextFieldRow(
                "活动地点",
                $draft.place,
                placeholder: "如：XX公园、XX商场儿童乐园、XX水族馆"
            )
            if !store.data.places.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("从游玩地库选择")
                        .font(.caption)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.data.sortedPlaces) { place in
                                Button(place.name) {
                                    if draft.place == place.name {
                                        draft.place = ""
                                    } else {
                                        draft.place = place.name
                                        let categories = ["公园", "商场", "游乐场", "水族馆", "图书馆", "亲子乐园", "其他"]
                                        if categories.contains(place.category) {
                                            draft.category = place.category
                                        }
                                    }
                                }
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    draft.place == place.name ? Theme.primaryContainer : Theme.background,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().stroke(
                                        draft.place == place.name ? Theme.primary : Color.black.opacity(0.12),
                                        lineWidth: 1
                                    )
                                )
                                .foregroundStyle(draft.place == place.name ? Theme.primary : Color.primary)
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            ChoiceChips(
                "地点类型",
                ["公园", "商场", "游乐场", "水族馆", "图书馆", "亲子乐园", "其他"],
                $draft.category
            )
            ScoreRow("喜爱打分", ["1", "2", "3", "4", "5"], $draft.rating)
            NumberField("活动时长", $draft.minutes, suffix: "分钟")
            TimeField("时间", $draft.time)
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow(
                "备注",
                $draft.note,
                minLines: 2,
                placeholder: "如：玩了滑梯、看了鱼、和小朋友一起玩"
            )
        }
    }

    private func save() {
        store.upsert(draft, in: \.outings)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.outings) }
        onClose()
    }
}

// MARK: - 情绪

private struct MoodSheet: View {
    let date: String
    let period: MoodPeriod
    let existing: Mood?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Mood

    init(date: String, period: MoodPeriod, existing: Mood?, onClose: @escaping () -> Void) {
        self.date = date
        self.period = period
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Mood()
        if existing == nil {
            initial.date = date
            initial.period = period.rawValue
        }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "😊 情绪 · \(period.label)",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            ScoreRow(
                "这个时段的状态",
                ["😭 哭闹", "😞 低落", "😐 平静", "😄 开心", "🤩 超开心"],
                $draft.score
            )
            TextFieldRow(
                "备注",
                $draft.note,
                minLines: 2,
                placeholder: "因为什么开心 / 闹脾气？"
            )
        }
    }

    private func save() {
        draft.period = period.rawValue
        if draft.score == 0 && draft.note.isEmpty {
            delete()
            return
        }
        store.upsert(draft, in: \.moods)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.moods) }
        onClose()
    }
}

// MARK: - 陪伴

private struct CompanionSheet: View {
    let date: String
    let existing: Companionship?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Companionship

    init(date: String, existing: Companionship?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Companionship()
        if existing == nil {
            initial.date = date
            initial.who = "妈妈"
            initial.phoneFree = true
        }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "👨‍👩‍👧 父母陪伴",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            ChoiceChips("谁陪伴", ["爸爸", "妈妈", "双方"], $draft.who)
            NumberField("高质量陪伴时长", $draft.minutes, suffix: "分钟")
            TextFieldRow(
                "做了什么",
                $draft.activity,
                minLines: 2,
                placeholder: "如：一起搭积木、公园散步、读绘本"
            )
            LabeledSwitch("全程放下手机", $draft.phoneFree)
            ScoreRow("陪伴到位自评", ["1", "2", "3", "4", "5"], $draft.selfScore)
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.companionships)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.companionships) }
        onClose()
    }
}

// MARK: - 幼儿园

private struct KindergartenSheet: View {
    let date: String
    let existing: Kindergarten?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Kindergarten

    init(date: String, existing: Kindergarten?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Kindergarten()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "🏫 幼儿园上午表现",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            ScoreRow("上午情绪", ["1", "2", "3", "4", "5"], $draft.moodScore)
            LabeledSwitch("吃饭情况好", $draft.ateWell)
            LabeledSwitch("午睡情况好", $draft.napWell)
            LabeledSwitch("积极参与活动", $draft.participated)
            TextFieldRow(
                "老师反馈",
                $draft.teacherFeedback,
                minLines: 3,
                placeholder: "记录老师说的话或家园联系册内容"
            )
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.kindergartens)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.kindergartens) }
        onClose()
    }
}

// MARK: - 游戏

private struct GameSheet: View {
    let date: String
    let existing: Game?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: Game

    init(date: String, existing: Game?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? Game()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "🎲 游戏设计",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TextFieldRow(
                "游戏名称",
                $draft.name,
                placeholder: "如：颜色分类小搬运工"
            )
            ChoiceChips(
                "锻炼目标",
                ["大运动", "精细动作", "语言", "认知", "社交", "艺术"],
                $draft.goal
            )
            TextFieldRow(
                "玩法设计",
                $draft.description,
                minLines: 4,
                placeholder: "准备什么、怎么玩、想锻炼什么能力"
            )
            LabeledSwitch("今天玩过了", $draft.played)
            ScoreRow("可乐喜爱度", ["1", "2", "3", "4", "5"], $draft.babyReaction)
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.games)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.games) }
        onClose()
    }
}

// MARK: - 绘本

private struct BookSheet: View {
    let date: String
    let existing: BookRecord?
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: BookRecord

    init(date: String, existing: BookRecord?, onClose: @escaping () -> Void) {
        self.date = date
        self.existing = existing
        self.onClose = onClose
        var initial = existing ?? BookRecord()
        if existing == nil {
            initial.date = date
            initial.timesRead = 1
        }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "📖 绘本讲解",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            TextFieldRow(
                "绘本名称",
                $draft.title,
                placeholder: "如：好饿的毛毛虫"
            )
            NumberField("讲解时长", $draft.minutes, suffix: "分钟")
            NumberField("今天读了几遍", $draft.timesRead, suffix: "遍")
            ScoreRow("可乐反应", ["1", "2", "3", "4", "5"], $draft.babyReaction)
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow(
                "备注",
                $draft.note,
                minLines: 2,
                placeholder: "讲了什么、可乐的反应、复述了什么"
            )
        }
    }

    private func save() {
        store.upsert(draft, in: \.books)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.books) }
        onClose()
    }
}
