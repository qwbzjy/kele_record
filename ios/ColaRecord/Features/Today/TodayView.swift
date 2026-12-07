import SwiftUI

private let moodEmojis = ["😭", "😞", "😐", "😄", "🤩"]
private let amountLabels = ["很少", "一般", "不错", "光盘"]
private let poopAmountLabels = ["少", "中", "多"]
private let qualityLabels = ["差", "一般", "好"]
private let intensityLabels = ["轻", "中", "大"]

struct TodayView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @State private var sheet: TodaySheet?

    private var data: BackupData { store.data }
    private var date: String { app.selectedDate }

    private func openSheet(_ value: TodaySheet) {
        guard SyncSettings.shared.config.isPrimary else {
            app.show("本机为只读设备，请在主设备上录入")
            return
        }
        sheet = value
    }

    private var recordedGroups: Int {
        var count = 0
        if data.night(on: date) != nil { count += 1 }
        if !data.naps(on: date).isEmpty { count += 1 }
        if MealType.allCases.contains(where: { data.meal(on: date, type: $0) != nil }) { count += 1 }
        if !data.poops(on: date).isEmpty { count += 1 }
        let categories = data.activeMedCategories
        let slots = categories.reduce(0) { $0 + $1.slots.count }
        let logs = data.medLogs(on: date).count
        if slots > 0 && logs >= slots { count += 1 }
        if !data.exercises(on: date).isEmpty { count += 1 }
        if !data.baths(on: date).isEmpty { count += 1 }
        if !data.outings(on: date).isEmpty { count += 1 }
        if !data.moods(on: date).isEmpty { count += 1 }
        if !data.companionships(on: date).isEmpty { count += 1 }
        if data.kindergarten(on: date) != nil { count += 1 }
        if !data.games(on: date).isEmpty { count += 1 }
        if !data.books(on: date).isEmpty { count += 1 }
        return count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                nightCard
                napCard
                mealCard
                poopCard
                medCard
                exerciseCard
                bathCard
                outingCard
                moodCard
                companionCard
                kindergartenCard
                gameCard
                bookCard
                Color.clear.frame(height: 24)
            }
            .padding(16)
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $sheet) { sheet in
            TodaySheetView(sheet: sheet, date: date) { self.sheet = nil }
                .environmentObject(store)
                .environmentObject(app)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("可乐成长记")
                    .font(.title2.weight(.bold))
                Spacer()
                Text("已记录 \(recordedGroups)/13 类")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.primary)
            }
            DateNavBar(date: date) { app.selectedDate = $0 }
        }
    }

    // MARK: - 夜间睡眠

    private var nightCard: some View {
        let night = data.night(on: date)
        return SectionCard(
            emoji: "🌙",
            title: "夜间睡眠",
            subtitle: "当晚入睡 → 次日清晨",
            actionText: night == nil ? "记录" : "编辑",
            onAction: { openSheet(.night(night)) }
        ) {
            if let night {
                VStack(alignment: .leading, spacing: 4) {
                    InfoRow("上床 / 入睡", [night.bedtime, night.sleepTime].filter { !$0.isEmpty }.joined(separator: " → "))
                    InfoRow("入睡时长", night.fallAsleepMinutes.map { "\($0) 分钟" } ?? "—")
                    InfoRow("夜醒", night.wakeCount > 0 ? "\(night.wakeCount) 次（\(night.wakeTimes)）" : "—")
                    InfoRow("早上醒来", night.morningWakeTime)
                    InfoRow(
                        "夜间时长",
                        DateUtils.durationText(
                            DateUtils.durationMinutes(
                                start: night.sleepTime.isEmpty ? night.bedtime : night.sleepTime,
                                end: night.morningWakeTime
                            )
                        )
                    )
                    InfoRow("睡眠质量", night.quality > 0 ? qualityLabels[night.quality - 1] : "—")
                    if !night.wakeReason.isEmpty { InfoRow("夜醒情况", night.wakeReason) }
                    if !night.note.isEmpty { InfoRow("备注", night.note) }
                }
            } else {
                EmptyHint("记录上床、入睡、夜醒和早上醒来的情况")
            }
        }
    }

    // MARK: - 午睡

    private var napCard: some View {
        let naps = data.naps(on: date)
        let total = naps.compactMap {
            DateUtils.durationMinutes(start: $0.startTime, end: $0.endTime)
        }.reduce(0, +)
        let subtitle: String? = naps.isEmpty
            ? nil
            : "今天共 \(naps.count) 次" + (total > 0 ? " · 约 \(DateUtils.durationText(total))" : "")

        return SectionCard(
            emoji: "😴",
            title: "午睡",
            subtitle: subtitle,
            actionText: "添加",
            onAction: { openSheet(.nap(nil)) }
        ) {
            if naps.isEmpty {
                EmptyHint("记录午睡起止时间、入睡快慢和质量")
            } else {
                VStack(spacing: 0) {
                    ForEach(naps) { nap in
                        EntryRow(
                            title: [nap.startTime, nap.endTime]
                                .filter { !$0.isEmpty }
                                .joined(separator: "-"),
                            subtitle: [
                                DateUtils.durationText(
                                    DateUtils.durationMinutes(start: nap.startTime, end: nap.endTime)
                                ),
                                nap.quality > 0 ? "质量\(qualityLabels[nap.quality - 1])" : "",
                                nap.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            onTap: { openSheet(.nap(nap)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 三餐与点心

    private var mealCard: some View {
        SectionCard(
            emoji: "🍚",
            title: "三餐与点心",
            subtitle: "早餐 · 午餐 · 晚餐 · 上午/下午点心"
        ) {
            VStack(spacing: 2) {
                ForEach(MealType.allCases, id: \.self) { type in
                    let meal = data.meal(on: date, type: type)
                    Button {
                        openSheet(.meal(type, meal))
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(type.label)
                                    .font(.subheadline.weight(.medium))
                                if let meal, !meal.time.isEmpty {
                                    Text(meal.time)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 64, alignment: .leading)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(meal?.food.isEmpty == false ? meal!.food : "未记录")
                                    .font(.subheadline)
                                    .foregroundStyle(meal == nil ? .secondary : .primary)
                                    .lineLimit(2)
                                let detail = [
                                    mealAmountText(meal?.amount ?? 0),
                                    meal?.note ?? ""
                                ].filter { !$0.isEmpty }.joined(separator: " · ")
                                if !detail.isEmpty {
                                    Text(detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                if let meal, !meal.photoList.isEmpty {
                                    PhotoThumbs(names: meal.photoList, size: 40)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 7)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func mealAmountText(_ amount: Int) -> String {
        guard amount >= 1, amount <= amountLabels.count else { return "" }
        return "食量\(amountLabels[amount - 1])"
    }

    // MARK: - 排便

    private var poopCard: some View {
        let poops = data.poops(on: date)
        return SectionCard(
            emoji: "💩",
            title: "拉臭臭",
            subtitle: poops.isEmpty ? nil : "今天 \(poops.count) 次",
            actionText: "添加",
            onAction: { openSheet(.poop(nil)) }
        ) {
            if poops.isEmpty {
                EmptyHint("记录性状、颜色、量和照片")
            } else {
                VStack(spacing: 0) {
                    ForEach(poops) { poop in
                        EntryRow(
                            title: [poop.time, poop.shape].filter { !$0.isEmpty }.joined(separator: " · "),
                            subtitle: [
                                poop.color,
                                poop.amount > 0 ? "量\(poopAmountLabels[poop.amount - 1])" : "",
                                poop.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            photos: poop.photoList,
                            onTap: { openSheet(.poop(poop)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 用药

    private var medCard: some View {
        let categories = data.activeMedCategories
        let slots = categories.reduce(0) { $0 + $1.slots.count }
        let done = data.medLogs(on: date).count
        let subtitle: String
        if categories.isEmpty {
            subtitle = "还没有添加正在吃的药物"
        } else if slots == 0 {
            subtitle = "未设置服用时间，去「药物」页编辑"
        } else {
            subtitle = "今日 \(min(done, slots))/\(slots) 次已完成"
        }

        return SectionCard(
            emoji: "💊",
            title: "用药打卡",
            subtitle: subtitle,
            actionText: "管理",
            onAction: { app.selectedTab = .meds }
        ) {
            if categories.isEmpty {
                EmptyHint("在「药物」页按类别添加，例如益生菌每天 2 次 08:00 / 20:00")
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(categories) { category in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(category.name)
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Text(category.dosage)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if category.slots.isEmpty {
                                Text("未设置服用时间")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(category.slots, id: \.self) { slot in
                                            let log = data.medLog(categoryId: category.id, date: date, slot: slot)
                                            Button {
                                                toggleMed(category: category, slot: slot)
                                            } label: {
                                                Text(log == nil ? slot : "\(slot) ✓")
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
                        }
                    }
                }
            }
        }
    }

    private func toggleMed(category: MedCategory, slot: String) {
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

    // MARK: - 运动

    private var exerciseCard: some View {
        let exercises = data.exercises(on: date)
        let total = exercises.reduce(0) { $0 + $1.minutes }
        return SectionCard(
            emoji: "🏃",
            title: "运动",
            subtitle: exercises.isEmpty ? nil : "今日共 \(total) 分钟",
            actionText: "添加",
            onAction: { openSheet(.exercise(nil)) }
        ) {
            if exercises.isEmpty {
                EmptyHint("户外跑跳、骑车、球类、游泳……记录类型和时长")
            } else {
                VStack(spacing: 0) {
                    ForEach(exercises) { exercise in
                        EntryRow(
                            title: "\(exercise.type) · \(exercise.minutes)分钟",
                            subtitle: [
                                exercise.time,
                                exercise.intensity > 0 ? "强度\(intensityLabels[exercise.intensity - 1])" : "",
                                exercise.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            onTap: { openSheet(.exercise(exercise)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 洗澡

    private var bathCard: some View {
        let baths = data.baths(on: date)
        return SectionCard(
            emoji: "🛁",
            title: "洗澡",
            subtitle: "本周已洗 \(data.weekBathCount(for: date)) 次",
            actionText: "添加",
            onAction: { openSheet(.bath(nil)) }
        ) {
            if baths.isEmpty {
                EmptyHint("记录洗澡时间、时长，以及今天有没有洗头")
            } else {
                VStack(spacing: 0) {
                    ForEach(baths) { bath in
                        EntryRow(
                            title: "\(bath.time) · \(bath.durationMinutes)分钟",
                            subtitle: [
                                bath.washedHair ? "洗头了" : "",
                                bath.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            onTap: { openSheet(.bath(bath)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 外出

    private var outingCard: some View {
        let outings = data.outings(on: date)
        return SectionCard(
            emoji: "📍",
            title: "外出活动",
            subtitle: outings.isEmpty ? "今天去了哪里？好不好玩？" : "今天 \(outings.count) 个地点",
            actionText: "添加",
            onAction: { openSheet(.outing(nil)) }
        ) {
            if outings.isEmpty {
                EmptyHint("记录地点、类型、喜爱打分和照片，回顾页会按喜爱度汇总")
            } else {
                VStack(spacing: 0) {
                    ForEach(outings) { outing in
                        EntryRow(
                            title: outing.place + " · " + (outing.rating > 0 ? "喜爱 \(outing.rating)/5" : "未打分"),
                            subtitle: [
                                outing.category,
                                "\(outing.minutes)分钟",
                                outing.time,
                                outing.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            photos: outing.photoList,
                            onTap: { openSheet(.outing(outing)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 情绪

    private var moodCard: some View {
        SectionCard(
            emoji: "😊",
            title: "情绪",
            subtitle: "早 · 中 · 晚 三个时段"
        ) {
            VStack(spacing: 10) {
                ForEach(MoodPeriod.allCases, id: \.self) { period in
                    let mood = data.mood(on: date, period: period)
                    HStack(spacing: 8) {
                        Text(period.label)
                            .font(.subheadline)
                            .frame(width: 44, alignment: .leading)
                        ForEach(Array(moodEmojis.enumerated()), id: \.offset) { index, emoji in
                            Button {
                                setMood(period, score: index + 1)
                            } label: {
                                Text(emoji)
                                    .font(.system(size: 20))
                                    .frame(width: 34, height: 34)
                                    .background(
                                        mood?.score == index + 1 ? Theme.primaryContainer : Color.clear,
                                        in: Circle()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer(minLength: 0)
                        if !(mood?.note.isEmpty ?? true) {
                            Button {
                                openSheet(.mood(period, mood))
                            } label: {
                                Image(systemName: "pencil")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func setMood(_ period: MoodPeriod, score: Int) {
        if var mood = data.mood(on: date, period: period) {
            mood.score = mood.score == score ? 0 : score
            store.upsert(mood, in: \.moods)
        } else {
            var mood = Mood()
            mood.date = date
            mood.period = period.rawValue
            mood.score = score
            store.upsert(mood, in: \.moods)
        }
    }

    // MARK: - 陪伴

    private var companionCard: some View {
        let items = data.companionships(on: date)
        let total = items.reduce(0) { $0 + $1.minutes }
        return SectionCard(
            emoji: "👨‍👩‍👧",
            title: "父母陪伴",
            subtitle: items.isEmpty ? "监督今天有没有高质量陪娃" : "今日共 \(total) 分钟",
            actionText: "添加",
            onAction: { openSheet(.companion(nil)) }
        ) {
            if items.isEmpty {
                EmptyHint("记录谁陪、陪了多久、做了什么、有没有放下手机")
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        EntryRow(
                            title: "\(item.who) · \(item.minutes)分钟",
                            subtitle: [
                                item.phoneFree ? "放下手机 ✓" : "看手机 ✗",
                                item.selfScore > 0 ? "自评 \(item.selfScore)/5" : "",
                                item.activity,
                                item.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            onTap: { openSheet(.companion(item)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 幼儿园

    private var kindergartenCard: some View {
        let item = data.kindergarten(on: date)
        return SectionCard(
            emoji: "🏫",
            title: "幼儿园上午表现",
            actionText: item == nil ? "记录" : "编辑",
            onAction: { openSheet(.kindergarten(item)) }
        ) {
            if let item {
                VStack(alignment: .leading, spacing: 4) {
                    InfoRow("上午情绪", item.moodScore > 0 ? "\(item.moodScore)/5" : "—")
                    InfoRow(
                        "状态",
                        [
                            item.ateWell ? "吃饭好" : "",
                            item.napWell ? "午睡好" : "",
                            item.participated ? "积极参与" : ""
                        ].filter { !$0.isEmpty }.joined(separator: " · ")
                    )
                    if !item.teacherFeedback.isEmpty { InfoRow("老师反馈", item.teacherFeedback) }
                    if !item.note.isEmpty { InfoRow("备注", item.note) }
                }
            } else {
                EmptyHint("记录上午情绪、吃饭午睡、参与度和老师反馈")
            }
        }
    }

    // MARK: - 游戏

    private var gameCard: some View {
        let games = data.games(on: date)
        return SectionCard(
            emoji: "🎲",
            title: "游戏设计",
            subtitle: games.isEmpty ? nil : "今天 \(games.count) 个",
            actionText: "添加",
            onAction: { openSheet(.game(nil)) }
        ) {
            if games.isEmpty {
                EmptyHint("记录游戏名称、锻炼目标、玩法和照片")
            } else {
                VStack(spacing: 0) {
                    ForEach(games) { game in
                        EntryRow(
                            title: "\(game.name) · \(game.played ? "已玩" : "未玩")",
                            subtitle: [
                                game.goal,
                                game.babyReaction > 0 ? "喜爱度 \(game.babyReaction)/5" : "",
                                game.description
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            photos: game.photoList,
                            onTap: { openSheet(.game(game)) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 绘本

    private var bookCard: some View {
        let books = data.books(on: date)
        let minutes = books.reduce(0) { $0 + $1.minutes }
        return SectionCard(
            emoji: "📖",
            title: "绘本讲解",
            subtitle: books.isEmpty ? nil : "今天 \(books.count) 本 · \(minutes) 分钟",
            actionText: "添加",
            onAction: { openSheet(.book(nil)) }
        ) {
            if books.isEmpty {
                EmptyHint("记录书名、讲解时长、遍数、宝宝反应和照片")
            } else {
                VStack(spacing: 0) {
                    ForEach(books) { book in
                        EntryRow(
                            title: book.title,
                            subtitle: [
                                "\(book.minutes)分钟",
                                "\(book.timesRead)遍",
                                book.babyReaction > 0 ? "反应 \(book.babyReaction)/5" : "",
                                book.note
                            ].filter { !$0.isEmpty }.joined(separator: " · "),
                            photos: book.photoList,
                            onTap: { openSheet(.book(book)) }
                        )
                    }
                }
            }
        }
    }
}
