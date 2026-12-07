import Foundation

/// 与安卓 BackupManager.kt 中的 BackupData 完全对应。
/// 顶层键名、顺序、默认值都按照 Kotlin @Serializable 的定义保留。
struct BackupData: Codable {
    var version: Int = 1
    var exportedAt: Int64 = 0
    var nightSleeps: [NightSleep] = []
    var naps: [Nap] = []
    var meals: [Meal] = []
    var poops: [Poop] = []
    var medCategories: [MedCategory] = []
    var medLogs: [MedLog] = []
    var exercises: [Exercise] = []
    var baths: [Bath] = []
    var outings: [Outing] = []
    var moods: [Mood] = []
    var companionships: [Companionship] = []
    var kindergartens: [Kindergarten] = []
    var games: [Game] = []
    var medicalReports: [MedicalReport] = []
    var books: [BookRecord] = []
    var links: [LinkItem] = []
    var places: [Place] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decodeIfPresent(Int.self, forKey: .version)) ?? 1
        exportedAt = (try? c.decodeIfPresent(Int64.self, forKey: .exportedAt))
            ?? Int64(Date().timeIntervalSince1970 * 1000)
        nightSleeps = (try? c.decodeIfPresent([NightSleep].self, forKey: .nightSleeps)) ?? []
        naps = (try? c.decodeIfPresent([Nap].self, forKey: .naps)) ?? []
        meals = (try? c.decodeIfPresent([Meal].self, forKey: .meals)) ?? []
        poops = (try? c.decodeIfPresent([Poop].self, forKey: .poops)) ?? []
        medCategories = (try? c.decodeIfPresent([MedCategory].self, forKey: .medCategories)) ?? []
        medLogs = (try? c.decodeIfPresent([MedLog].self, forKey: .medLogs)) ?? []
        exercises = (try? c.decodeIfPresent([Exercise].self, forKey: .exercises)) ?? []
        baths = (try? c.decodeIfPresent([Bath].self, forKey: .baths)) ?? []
        outings = (try? c.decodeIfPresent([Outing].self, forKey: .outings)) ?? []
        moods = (try? c.decodeIfPresent([Mood].self, forKey: .moods)) ?? []
        companionships = (try? c.decodeIfPresent([Companionship].self, forKey: .companionships)) ?? []
        kindergartens = (try? c.decodeIfPresent([Kindergarten].self, forKey: .kindergartens)) ?? []
        games = (try? c.decodeIfPresent([Game].self, forKey: .games)) ?? []
        medicalReports = (try? c.decodeIfPresent([MedicalReport].self, forKey: .medicalReports)) ?? []
        books = (try? c.decodeIfPresent([BookRecord].self, forKey: .books)) ?? []
        links = (try? c.decodeIfPresent([LinkItem].self, forKey: .links)) ?? []
        places = (try? c.decodeIfPresent([Place].self, forKey: .places)) ?? []
    }

    /// 与安卓 recordCount 完全一致：所有列表长度之和（不含未知键）。
    var recordCount: Int {
        nightSleeps.count + naps.count + meals.count + poops.count +
            medCategories.count + medLogs.count + exercises.count + baths.count +
            outings.count + moods.count + companionships.count + kindergartens.count +
            games.count + medicalReports.count + books.count + links.count +
            places.count
    }

    /// 备份/上传需要打包的照片，顺序与安卓 photoNames() 一致。
    var photoNames: [String] {
        var seen = Set<String>()
        var result: [String] = []
        let candidates = poops.flatMap(\.photoList)
            + meals.flatMap(\.photoList)
            + games.flatMap(\.photoList)
            + medicalReports.flatMap(\.photoList)
            + books.flatMap(\.photoList)
            + outings.flatMap(\.photoList)
            + places.flatMap(\.photoList)
        for name in candidates where PhotoName.isValid(name) && !seen.contains(name) {
            seen.insert(name)
            result.append(name)
        }
        return result
    }

    static func timestamp() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }
}

enum PhotoName {
    private static let pattern = "^[A-Za-z0-9_-]{1,80}\\.(jpg|jpeg|png|webp)$"

    static func isValid(_ name: String) -> Bool {
        name.range(of: pattern, options: .regularExpression) != nil
    }
}

enum BackupJSON {
    static func encoder(pretty: Bool) -> JSONEncoder {
        let encoder = JSONEncoder()
        if pretty {
            encoder.outputFormatting = [.prettyPrinted]
        }
        return encoder
    }

    static let decoder = JSONDecoder()
}
