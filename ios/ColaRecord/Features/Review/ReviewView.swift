import SwiftUI

private let emojiByScore = ["😭", "😞", "😐", "😄", "🤩"]

private struct ReportTarget: Identifiable {
    let id = UUID()
    let report: MedicalReport?
}

struct ReviewView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @State private var reportTarget: ReportTarget?

    private var data: BackupData { store.data }
    private var date: String { app.selectedDate }
    private var stats: WeekStats {
        WeekStats.compute(from: data, endDate: date, days: 7)
    }
    private var placeStats: [PlaceStat] {
        PlaceStat.compute(from: data)
    }

    private func writable() -> Bool {
        if SyncSettings.shared.config.isPrimary { return true }
        app.show("本机为只读设备，请在主设备上录入")
        return false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                dayCard
                statsCard
                placesCard
                reportsCard
                Color.clear.frame(height: 24)
            }
            .padding(16)
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $reportTarget) { item in
            ReportSheet(existing: item.report, date: date) { reportTarget = nil }
                .environmentObject(store)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("回顾")
                .font(.title2.weight(.bold))
            DateNavBar(date: date) { app.selectedDate = $0 }
        }
    }

    // MARK: - 当天摘要

    private var dayCard: some View {
        let nights = data.nights(on: date)
        let naps = data.naps(on: date)
        let meals = data.meals(on: date)
        let poops = data.poops(on: date)
        let exercises = data.exercises(on: date)
        let baths = data.baths(on: date)
        let outings = data.outings(on: date)
        let moods = data.moods(on: date)
        let companions = data.companionships(on: date)
        let kindergarten = data.kindergarten(on: date)
        let games = data.games(on: date)
        let books = data.books(on: date)
        let medLogs = data.medLogs(on: date)

        let isEmpty = nights.isEmpty && naps.isEmpty && meals.isEmpty && poops.isEmpty
            && exercises.isEmpty && baths.isEmpty && outings.isEmpty && moods.isEmpty
            && companions.isEmpty && kindergarten == nil && games.isEmpty && books.isEmpty
            && medLogs.isEmpty

        return SectionCard(emoji: "📋", title: "这一天的记录") {
            if isEmpty {
                EmptyHint("这一天还没有记录")
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    if let night = nights.first {
                        InfoRow(
                            "夜间睡眠",
                            [
                                night.sleepTime.isEmpty ? night.bedtime : night.sleepTime,
                                night.morningWakeTime
                            ].filter { !$0.isEmpty }.joined(separator: " → ")
                                + (night.fallAsleepMinutes.map { "，入睡\($0)分" } ?? "")
                        )
                    }
                    if !naps.isEmpty {
                        InfoRow(
                            "午睡",
                            naps.map { nap in
                                [nap.startTime, nap.endTime]
                                    .filter { !$0.isEmpty }
                                    .joined(separator: "-")
                            }.joined(separator: "；")
                        )
                    }
                    if !meals.isEmpty {
                        let line = meals
                            .sorted { mealOrder($0) < mealOrder($1) }
                            .map { "\(MealType(rawValue: $0.type)?.label ?? $0.type) \($0.food.isEmpty ? "已记" : $0.food)" }
                            .joined(separator: "；")
                        InfoRow("饮食", line)
                    }
                    if !poops.isEmpty { InfoRow("排便", "\(poops.count) 次") }
                    if !medLogs.isEmpty { InfoRow("用药打卡", "\(medLogs.count) 次") }
                    if !exercises.isEmpty {
                        InfoRow("运动", "\(exercises.reduce(0) { $0 + $1.minutes }) 分钟")
                    }
                    if !baths.isEmpty { InfoRow("洗澡", "\(baths.count) 次") }
                    if !outings.isEmpty {
                        InfoRow(
                            "外出",
                            outings.map { outing in
                                (outing.place.isEmpty ? "未命名地点" : outing.place)
                                    + (outing.rating > 0 ? " \(outing.rating)分" : "")
                            }.joined(separator: "；")
                        )
                    }
                    if !moods.isEmpty {
                        let line = MoodPeriod.allCases.map { period in
                            let score = moods.first { $0.period == period.rawValue }?.score ?? 0
                            return String(period.label.prefix(1)) + (emojiByScore.indices.contains(score - 1) ? emojiByScore[score - 1] : "—")
                        }.joined(separator: "   ")
                        InfoRow("情绪", line)
                    }
                    if !companions.isEmpty {
                        InfoRow("陪伴", "\(companions.reduce(0) { $0 + $1.minutes }) 分钟")
                    }
                    if let kindergarten {
                        InfoRow(
                            "幼儿园",
                            [
                                kindergarten.moodScore > 0 ? "情绪\(kindergarten.moodScore)/5" : "",
                                kindergarten.ateWell ? "吃饭好" : "",
                                kindergarten.napWell ? "午睡好" : "",
                                kindergarten.participated ? "积极参与" : "",
                                kindergarten.teacherFeedback
                            ].filter { !$0.isEmpty }.joined(separator: " · ")
                        )
                    }
                    if !games.isEmpty {
                        InfoRow("游戏", games.map { $0.name.isEmpty ? "未命名" : $0.name }.joined(separator: "；"))
                    }
                    if !books.isEmpty {
                        InfoRow("绘本", books.map { $0.title.isEmpty ? "未命名" : $0.title }.joined(separator: "；"))
                    }
                }
            }
        }
    }

    private func mealOrder(_ meal: Meal) -> Int {
        MealType.allCases.firstIndex { $0.rawValue == meal.type } ?? 99
    }

    // MARK: - 7 天统计

    private var statsCard: some View {
        let s = stats
        let labels = s.days.map { String(DateUtils.weekday($0.date).dropFirst()) }
        return SectionCard(emoji: "📊", title: "最近 7 天统计") {
            VStack(alignment: .leading, spacing: 8) {
                Text("睡眠（小时）")
                    .font(.subheadline.weight(.semibold))
                MiniBarChart(
                    values: s.days.map { $0.sleepHours + $0.napHours },
                    labels: labels,
                    color: Theme.primary
                )
                InfoRow("平均夜间睡眠", DateUtils.hourText(s.sleepAvgHours))
                InfoRow("平均午睡", DateUtils.hourText(s.napAvgHours))
                InfoRow("平均入睡耗时", s.avgFallAsleepMinutes.map { String(format: "%.0f 分钟", $0) } ?? "—")
                InfoRow("平均夜醒", s.avgWakeCount.map { String(format: "%.1f 次", $0) } ?? "—")

                Text("运动（分钟）")
                    .font(.subheadline.weight(.semibold))
                MiniBarChart(
                    values: s.days.map { Double($0.exerciseMinutes) },
                    labels: labels,
                    color: Theme.secondary
                )
                InfoRow("运动总时长", "\(s.exerciseTotal) 分钟")

                Text("排便（次）")
                    .font(.subheadline.weight(.semibold))
                MiniBarChart(
                    values: s.days.map { Double($0.poopCount) },
                    labels: labels,
                    color: Theme.tertiary
                )
                InfoRow("一周排便", "\(s.poopTotal) 次")

                Text("父母陪伴（分钟）")
                    .font(.subheadline.weight(.semibold))
                MiniBarChart(
                    values: s.days.map { Double($0.companionMinutes) },
                    labels: labels,
                    color: Theme.primary
                )
                InfoRow("爸爸陪伴", "\(s.dadMinutes) 分钟")
                InfoRow("妈妈陪伴", "\(s.momMinutes) 分钟")
                InfoRow("陪伴到位自评", s.companionAvgScore.map { String(format: "%.1f / 5", $0) } ?? "—")
                InfoRow("放下手机比例", s.phoneFreeRate.map { "\(Int($0 * 100))%" } ?? "—")

                let moodValues = s.days.compactMap(\.moodAvg)
                InfoRow(
                    "情绪周均",
                    moodValues.isEmpty ? "—" : String(format: "%.1f / 5", moodValues.reduce(0, +) / Double(moodValues.count))
                )
                InfoRow("本周洗澡", "\(s.bathCount) 次")
                InfoRow("本周外出", "\(s.outingCount) 次")
                InfoRow("幼儿园情绪均分", s.kindergartenAvg.map { String(format: "%.1f / 5", $0) } ?? "—")
                InfoRow("游戏 / 绘本", "\(s.gameCount) 个 / \(s.bookCount) 本")
                InfoRow("绘本总时长", "\(s.bookMinutes) 分钟")
                InfoRow("用药打卡", "\(s.medTakenCount) 次")
                InfoRow("有三餐记录的天数", "\(s.mealDays) 天")
            }
        }
    }

    // MARK: - 喜欢去的地方

    private var placesCard: some View {
        SectionCard(
            emoji: "📍",
            title: "喜欢去的地方",
            subtitle: placeStats.isEmpty ? nil : "共 \(placeStats.count) 个地点"
        ) {
            if placeStats.isEmpty {
                EmptyHint("录入外出活动并打分后，这里会按喜爱度汇总常去的地点")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(placeStats.prefix(15).enumerated()), id: \.element.id) { index, stat in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(index + 1)")
                                .font(.caption)
                                .foregroundStyle(Theme.primary)
                                .frame(width: 22, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(stat.place)
                                        .font(.subheadline.weight(.medium))
                                    if !stat.category.isEmpty {
                                        Tag(stat.category)
                                    }
                                }
                                Text(placeDetail(stat))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
        }
    }

    private func placeDetail(_ stat: PlaceStat) -> String {
        var parts = ["去 \(stat.visits) 次"]
        parts.append(stat.avgRating.map { String(format: "平均 %.1f 分", $0) } ?? "未打分")
        if stat.totalMinutes > 0 {
            parts.append("累计 \(stat.totalMinutes) 分钟")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 医生报告

    private var reportsCard: some View {
        let reports = data.medicalReports(on: date)
        return SectionCard(
            emoji: "🏥",
            title: "医生报告资料",
            subtitle: "接种、体检、化验、诊断记录",
            actionText: "添加",
            onAction: {
                guard writable() else { return }
                reportTarget = ReportTarget(report: nil)
            }
        ) {
            if reports.isEmpty {
                EmptyHint("保存体检报告、化验单、医嘱，支持拍照留存")
            } else {
                VStack(spacing: 0) {
                    ForEach(reports) { report in
                        Button {
                            guard writable() else { return }
                            reportTarget = ReportTarget(report: report)
                        } label: {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("\(report.date)  \(report.title.isEmpty ? "医生报告" : report.title)")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    let sub = [report.hospital, report.doctor, report.content]
                                        .filter { !$0.isEmpty }
                                        .joined(separator: " · ")
                                    if !sub.isEmpty {
                                        Text(sub)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    if !report.photoList.isEmpty {
                                        PhotoThumbs(names: report.photoList, size: 44)
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "pencil")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.onSurfaceVariant)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
