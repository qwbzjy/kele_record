import Foundation

struct DayStat: Identifiable {
    let date: String
    let sleepHours: Double
    let napHours: Double
    let exerciseMinutes: Int
    let poopCount: Int
    let moodAvg: Double?
    let companionMinutes: Int

    var id: String { date }
}

struct WeekStats {
    let days: [DayStat]
    let avgFallAsleepMinutes: Double?
    let avgWakeCount: Double?
    let sleepAvgHours: Double?
    let napAvgHours: Double?
    let exerciseTotal: Int
    let poopTotal: Int
    let bathCount: Int
    let outingCount: Int
    let dadMinutes: Int
    let momMinutes: Int
    let companionAvgScore: Double?
    let phoneFreeRate: Double?
    let kindergartenAvg: Double?
    let gameCount: Int
    let bookCount: Int
    let bookMinutes: Int
    let medTakenCount: Int
    let mealDays: Int

    static func compute(from data: BackupData, endDate: String, days count: Int) -> WeekStats {
        let dates = DateUtils.lastNDays(end: endDate, n: count)
        guard let from = dates.first, let to = dates.last else {
            return WeekStats(
                days: [], avgFallAsleepMinutes: nil, avgWakeCount: nil,
                sleepAvgHours: nil, napAvgHours: nil, exerciseTotal: 0,
                poopTotal: 0, bathCount: 0, outingCount: 0, dadMinutes: 0,
                momMinutes: 0, companionAvgScore: nil, phoneFreeRate: nil,
                kindergartenAvg: nil, gameCount: 0, bookCount: 0,
                bookMinutes: 0, medTakenCount: 0, mealDays: 0
            )
        }

        var dayStats: [DayStat] = []
        for date in dates {
            let nights = data.nights(on: date)
            let sleepMinutes = nights.compactMap { night in
                DateUtils.durationMinutes(
                    start: night.sleepTime.isEmpty ? night.bedtime : night.sleepTime,
                    end: night.morningWakeTime
                )
            }.reduce(0, +)

            let napMinutes = data.naps(on: date).compactMap { nap in
                DateUtils.durationMinutes(start: nap.startTime, end: nap.endTime)
            }.reduce(0, +)

            let exerciseMinutes = data.exercises(on: date).reduce(0) { $0 + $1.minutes }
            let poopCount = data.poops(on: date).count
            let companionMinutes = data.companionships(on: date).reduce(0) { $0 + $1.minutes }
            let moodScores = data.moods(on: date).map(\.score).filter { $0 > 0 }
            let moodAvg = moodScores.isEmpty
                ? nil
                : Double(moodScores.reduce(0, +)) / Double(moodScores.count)

            dayStats.append(
                DayStat(
                    date: date,
                    sleepHours: Double(sleepMinutes) / 60,
                    napHours: Double(napMinutes) / 60,
                    exerciseMinutes: exerciseMinutes,
                    poopCount: poopCount,
                    moodAvg: moodAvg,
                    companionMinutes: companionMinutes
                )
            )
        }

        let nights = data.nightSleeps.filter { DateUtils.inRange($0.date, from: from, to: to) }
        let companions = data.companionships.filter { DateUtils.inRange($0.date, from: from, to: to) }
        let kindergartens = data.kindergartens.filter { DateUtils.inRange($0.date, from: from, to: to) }
        let meals = data.meals.filter { DateUtils.inRange($0.date, from: from, to: to) }
        let books = data.books.filter { DateUtils.inRange($0.date, from: from, to: to) }

        let fallAsleepValues = nights.compactMap(\.fallAsleepMinutes).map(Double.init)
        let wakeValues = nights.map { Double($0.wakeCount) }

        let sleepDays = dayStats.map(\.sleepHours).filter { $0 > 0 }
        let napDays = dayStats.map(\.napHours).filter { $0 > 0 }

        var dadMinutes = 0.0
        var momMinutes = 0.0
        for item in companions {
            let minutes = Double(item.minutes)
            if item.who.contains("双方") {
                dadMinutes += minutes / 2
                momMinutes += minutes / 2
            } else if item.who.contains("爸爸") {
                dadMinutes += minutes
            } else if item.who.contains("妈妈") {
                momMinutes += minutes
            }
        }

        let selfScores = companions.map(\.selfScore).filter { $0 > 0 }.map(Double.init)
        let kgScores = kindergartens.map(\.moodScore).filter { $0 > 0 }.map(Double.init)

        return WeekStats(
            days: dayStats,
            avgFallAsleepMinutes: mean(fallAsleepValues),
            avgWakeCount: mean(wakeValues),
            sleepAvgHours: mean(sleepDays),
            napAvgHours: mean(napDays),
            exerciseTotal: dayStats.reduce(0) { $0 + $1.exerciseMinutes },
            poopTotal: dayStats.reduce(0) { $0 + $1.poopCount },
            bathCount: data.baths.filter { DateUtils.inRange($0.date, from: from, to: to) }.count,
            outingCount: data.outings.filter { DateUtils.inRange($0.date, from: from, to: to) }.count,
            dadMinutes: Int(dadMinutes.rounded()),
            momMinutes: Int(momMinutes.rounded()),
            companionAvgScore: mean(selfScores),
            phoneFreeRate: companions.isEmpty
                ? nil
                : Double(companions.filter(\.phoneFree).count) / Double(companions.count),
            kindergartenAvg: mean(kgScores),
            gameCount: data.games.filter { DateUtils.inRange($0.date, from: from, to: to) }.count,
            bookCount: books.count,
            bookMinutes: books.reduce(0) { $0 + $1.minutes },
            medTakenCount: data.medLogs.filter { DateUtils.inRange($0.date, from: from, to: to) }.count,
            mealDays: Set(meals.map(\.date)).count
        )
    }

    private static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}

struct PlaceStat: Identifiable {
    let place: String
    let category: String
    let visits: Int
    let avgRating: Double?
    let totalMinutes: Int

    var id: String { place }

    static func compute(from data: BackupData) -> [PlaceStat] {
        let grouped = Dictionary(grouping: data.outings) { outing -> String in
            let trimmed = outing.place.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? "未命名地点" : trimmed
        }
        return grouped.map { place, outings -> PlaceStat in
            let ratings = outings.map(\.rating).filter { $0 > 0 }.map(Double.init)
            let categories = outings.map(\.category).filter { !$0.isEmpty }
            let category = mostFrequent(categories) ?? ""
            return PlaceStat(
                place: place,
                category: category,
                visits: outings.count,
                avgRating: ratings.isEmpty ? nil : ratings.reduce(0, +) / Double(ratings.count),
                totalMinutes: outings.reduce(0) { $0 + $1.minutes }
            )
        }
        .sorted { lhs, rhs in
            let left = lhs.avgRating ?? -1
            let right = rhs.avgRating ?? -1
            if left != right { return left > right }
            return lhs.visits > rhs.visits
        }
    }

    private static func mostFrequent(_ values: [String]) -> String? {
        var counts: [String: Int] = [:]
        for value in values { counts[value, default: 0] += 1 }
        return counts.max { $0.value < $1.value }?.key
    }
}
