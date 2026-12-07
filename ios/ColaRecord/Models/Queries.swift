import Foundation

extension BackupData {
    func nights(on date: String) -> [NightSleep] {
        nightSleeps.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func night(on date: String) -> NightSleep? { nights(on: date).first }

    func naps(on date: String) -> [Nap] {
        naps.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func meal(on date: String, type: MealType) -> Meal? {
        meals.filter { $0.date == date && $0.type == type.rawValue }
            .max { $0.id < $1.id }
    }

    func meals(on date: String) -> [Meal] {
        meals.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func poops(on date: String) -> [Poop] {
        poops.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func exercises(on date: String) -> [Exercise] {
        exercises.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func baths(on date: String) -> [Bath] {
        baths.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func outings(on date: String) -> [Outing] {
        outings.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func mood(on date: String, period: MoodPeriod) -> Mood? {
        moods.first { $0.date == date && $0.period == period.rawValue }
    }

    func moods(on date: String) -> [Mood] {
        moods.filter { $0.date == date }
    }

    func companionships(on date: String) -> [Companionship] {
        companionships.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func kindergarten(on date: String) -> Kindergarten? {
        kindergartens.filter { $0.date == date }.max { $0.id < $1.id }
    }

    func games(on date: String) -> [Game] {
        games.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func books(on date: String) -> [BookRecord] {
        books.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    func medicalReports(on date: String) -> [MedicalReport] {
        medicalReports.filter { $0.date == date }.sorted { $0.id > $1.id }
    }

    var allMedicalReports: [MedicalReport] {
        medicalReports.sorted { $0.date > $1.date }
    }

    var activeMedCategories: [MedCategory] {
        medCategories.filter { $0.active }.sorted { $0.id < $1.id }
    }

    func medLogs(on date: String) -> [MedLog] {
        medLogs.filter { $0.date == date }
    }

    func medLog(categoryId: Int64, date: String, slot: String) -> MedLog? {
        medLogs.first { $0.categoryId == categoryId && $0.date == date && $0.slot == slot }
    }

    var sortedPlaces: [Place] {
        places.sorted { lhs, rhs in
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id > rhs.id
        }
    }

    func weekBathCount(for date: String) -> Int {
        let range = DateUtils.weekRange(date)
        return baths.filter { DateUtils.inRange($0.date, from: range.from, to: range.to) }.count
    }
}
