import Foundation

// 与安卓 app/src/main/java/com/cola/record/data/Entities.kt 逐字段对应。
// 所有字段在 JSON 中都可能出现；缺失时使用与 Kotlin 构造函数一致的默认值。

protocol Entity: Codable, Identifiable, Equatable where ID == Int64 {
    var id: Int64 { get set }
    init()
}

private extension KeyedDecodingContainer {
    func value<T: Decodable>(_ key: Key, _ fallback: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? fallback
    }
}

func decodePhotoList(_ raw: String) -> [String] {
    raw.split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
}

func encodePhotoList(_ names: [String]) -> String {
    names.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        .joined(separator: ",")
}

// MARK: - 夜间睡眠

struct NightSleep: Entity {
    var id: Int64 = 0
    var date: String = ""
    var bedtime: String = ""
    var sleepTime: String = ""
    var fallAsleepMinutes: Int? = nil
    var wakeTimes: String = ""
    var wakeCount: Int = 0
    var wakeReason: String = ""
    var morningWakeTime: String = ""
    var quality: Int = 0
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        bedtime = c.value(.bedtime, "")
        sleepTime = c.value(.sleepTime, "")
        fallAsleepMinutes = try? c.decodeIfPresent(Int.self, forKey: .fallAsleepMinutes)
        wakeTimes = c.value(.wakeTimes, "")
        wakeCount = c.value(.wakeCount, 0)
        wakeReason = c.value(.wakeReason, "")
        morningWakeTime = c.value(.morningWakeTime, "")
        quality = c.value(.quality, 0)
        note = c.value(.note, "")
    }
}

// MARK: - 午睡

struct Nap: Entity {
    var id: Int64 = 0
    var date: String = ""
    var startTime: String = ""
    var endTime: String = ""
    var fallAsleepMinutes: Int? = nil
    var quality: Int = 0
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        startTime = c.value(.startTime, "")
        endTime = c.value(.endTime, "")
        fallAsleepMinutes = try? c.decodeIfPresent(Int.self, forKey: .fallAsleepMinutes)
        quality = c.value(.quality, 0)
        note = c.value(.note, "")
    }
}

// MARK: - 三餐与点心

enum MealType: String, CaseIterable {
    case breakfast, lunch, dinner, snack1, snack2

    var label: String {
        switch self {
        case .breakfast: return "早餐"
        case .lunch: return "午餐"
        case .dinner: return "晚餐"
        case .snack1: return "上午点心"
        case .snack2: return "下午点心"
        }
    }
}

struct Meal: Entity {
    var id: Int64 = 0
    var date: String = ""
    var type: String = ""
    var time: String = ""
    var food: String = ""
    var amount: Int = 0
    var photos: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        type = c.value(.type, "")
        time = c.value(.time, "")
        food = c.value(.food, "")
        amount = c.value(.amount, 0)
        photos = c.value(.photos, "")
        note = c.value(.note, "")
    }

    var photoList: [String] { decodePhotoList(photos) }
}

// MARK: - 排便

struct Poop: Entity {
    var id: Int64 = 0
    var date: String = ""
    var time: String = ""
    var shape: String = ""
    var color: String = ""
    var amount: Int = 0
    var photos: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        time = c.value(.time, "")
        shape = c.value(.shape, "")
        color = c.value(.color, "")
        amount = c.value(.amount, 0)
        photos = c.value(.photos, "")
        note = c.value(.note, "")
    }

    var photoList: [String] { decodePhotoList(photos) }
}

// MARK: - 药物

struct MedCategory: Entity {
    var id: Int64 = 0
    var name: String = ""
    var timesPerDay: Int = 1
    var plannedTimes: String = ""
    var dosage: String = ""
    var active: Bool = true
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        name = c.value(.name, "")
        timesPerDay = c.value(.timesPerDay, 1)
        plannedTimes = c.value(.plannedTimes, "")
        dosage = c.value(.dosage, "")
        active = c.value(.active, true)
        note = c.value(.note, "")
    }

    var slots: [String] {
        plannedTimes.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

struct MedLog: Entity {
    var id: Int64 = 0
    var categoryId: Int64 = 0
    var date: String = ""
    var slot: String = ""
    var takenAt: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        categoryId = c.value(.categoryId, 0)
        date = c.value(.date, "")
        slot = c.value(.slot, "")
        takenAt = c.value(.takenAt, "")
        note = c.value(.note, "")
    }
}

// MARK: - 运动 / 洗澡

struct Exercise: Entity {
    var id: Int64 = 0
    var date: String = ""
    var type: String = ""
    var minutes: Int = 0
    var intensity: Int = 0
    var time: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        type = c.value(.type, "")
        minutes = c.value(.minutes, 0)
        intensity = c.value(.intensity, 0)
        time = c.value(.time, "")
        note = c.value(.note, "")
    }
}

struct Bath: Entity {
    var id: Int64 = 0
    var date: String = ""
    var time: String = ""
    var durationMinutes: Int = 0
    var washedHair: Bool = false
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        time = c.value(.time, "")
        durationMinutes = c.value(.durationMinutes, 0)
        washedHair = c.value(.washedHair, false)
        note = c.value(.note, "")
    }
}

// MARK: - 外出

struct Outing: Entity {
    var id: Int64 = 0
    var date: String = ""
    var place: String = ""
    var category: String = ""
    var rating: Int = 0
    var minutes: Int = 0
    var time: String = ""
    var note: String = ""
    var photos: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        place = c.value(.place, "")
        category = c.value(.category, "")
        rating = c.value(.rating, 0)
        minutes = c.value(.minutes, 0)
        time = c.value(.time, "")
        note = c.value(.note, "")
        photos = c.value(.photos, "")
    }

    var photoList: [String] { decodePhotoList(photos) }
}

// MARK: - 情绪 / 陪伴

enum MoodPeriod: String, CaseIterable {
    case morning, noon, evening

    var label: String {
        switch self {
        case .morning: return "早上"
        case .noon: return "中午"
        case .evening: return "晚上"
        }
    }
}

struct Mood: Entity {
    var id: Int64 = 0
    var date: String = ""
    var period: String = ""
    var score: Int = 0
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        period = c.value(.period, "")
        score = c.value(.score, 0)
        note = c.value(.note, "")
    }
}

struct Companionship: Entity {
    var id: Int64 = 0
    var date: String = ""
    var who: String = ""
    var minutes: Int = 0
    var activity: String = ""
    var phoneFree: Bool = true
    var selfScore: Int = 0
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        who = c.value(.who, "")
        minutes = c.value(.minutes, 0)
        activity = c.value(.activity, "")
        phoneFree = c.value(.phoneFree, true)
        selfScore = c.value(.selfScore, 0)
        note = c.value(.note, "")
    }
}

// MARK: - 幼儿园 / 游戏 / 绘本

struct Kindergarten: Entity {
    var id: Int64 = 0
    var date: String = ""
    var moodScore: Int = 0
    var ateWell: Bool = false
    var napWell: Bool = false
    var participated: Bool = false
    var teacherFeedback: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        moodScore = c.value(.moodScore, 0)
        ateWell = c.value(.ateWell, false)
        napWell = c.value(.napWell, false)
        participated = c.value(.participated, false)
        teacherFeedback = c.value(.teacherFeedback, "")
        note = c.value(.note, "")
    }
}

struct Game: Entity {
    var id: Int64 = 0
    var date: String = ""
    var name: String = ""
    var goal: String = ""
    var description: String = ""
    var played: Bool = false
    var babyReaction: Int = 0
    var photos: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        name = c.value(.name, "")
        goal = c.value(.goal, "")
        description = c.value(.description, "")
        played = c.value(.played, false)
        babyReaction = c.value(.babyReaction, 0)
        photos = c.value(.photos, "")
        note = c.value(.note, "")
    }

    var photoList: [String] { decodePhotoList(photos) }
}

struct BookRecord: Entity {
    var id: Int64 = 0
    var date: String = ""
    var title: String = ""
    var minutes: Int = 0
    var timesRead: Int = 1
    var babyReaction: Int = 0
    var photos: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        title = c.value(.title, "")
        minutes = c.value(.minutes, 0)
        timesRead = c.value(.timesRead, 1)
        babyReaction = c.value(.babyReaction, 0)
        photos = c.value(.photos, "")
        note = c.value(.note, "")
    }

    var photoList: [String] { decodePhotoList(photos) }
}

// MARK: - 医生报告 / 资料库

struct MedicalReport: Entity {
    var id: Int64 = 0
    var date: String = ""
    var hospital: String = ""
    var doctor: String = ""
    var title: String = ""
    var content: String = ""
    var photos: String = ""
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        date = c.value(.date, "")
        hospital = c.value(.hospital, "")
        doctor = c.value(.doctor, "")
        title = c.value(.title, "")
        content = c.value(.content, "")
        photos = c.value(.photos, "")
        note = c.value(.note, "")
    }

    var photoList: [String] { decodePhotoList(photos) }
}

struct LinkItem: Entity {
    var id: Int64 = 0
    var url: String = ""
    var title: String = ""
    var platform: String = "其他"
    var tags: String = ""
    var note: String = ""
    var createdAt: Int64 = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        url = c.value(.url, "")
        title = c.value(.title, "")
        platform = c.value(.platform, "其他")
        tags = c.value(.tags, "")
        note = c.value(.note, "")
        createdAt = c.value(.createdAt, 0)
    }
}

// MARK: - 周边游玩地

struct Place: Entity {
    var id: Int64 = 0
    var name: String = ""
    var category: String = ""
    var address: String = ""
    var distance: String = ""
    var ageRange: String = ""
    var fee: String = ""
    var openHours: String = ""
    var facilities: String = ""
    var rating: Int = 0
    var note: String = ""
    var photos: String = ""
    var createdAt: Int64 = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, 0)
        name = c.value(.name, "")
        category = c.value(.category, "")
        address = c.value(.address, "")
        distance = c.value(.distance, "")
        ageRange = c.value(.ageRange, "")
        fee = c.value(.fee, "")
        openHours = c.value(.openHours, "")
        facilities = c.value(.facilities, "")
        rating = c.value(.rating, 0)
        note = c.value(.note, "")
        photos = c.value(.photos, "")
        createdAt = c.value(.createdAt, 0)
    }

    var photoList: [String] { decodePhotoList(photos) }
}
