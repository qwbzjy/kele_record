import Foundation

enum DateUtils {
    private static let isoFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "HH:mm"
        return f
    }()

    static var today: String { isoFormatter.string(from: Date()) }

    static func nowTime() -> String { timeFormatter.string(from: Date()) }

    static func parseDate(_ iso: String) -> Date? { isoFormatter.date(from: iso) }

    static func isoString(from date: Date) -> String { isoFormatter.string(from: date) }

    static func shift(_ date: String, _ days: Int) -> String {
        guard let d = parseDate(date),
              let shifted = Calendar.current.date(byAdding: .day, value: days, to: d)
        else { return date }
        return isoString(from: shifted)
    }

    static func displayDate(_ date: String) -> String {
        guard let d = parseDate(date) else { return date }
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "\(c.year ?? 0)年\(c.month ?? 0)月\(c.day ?? 0)日"
    }

    static func weekday(_ date: String) -> String {
        guard let d = parseDate(date) else { return "" }
        // Calendar: 1 = Sunday ... 7 = Saturday. Kotlin: Monday = 1 ... Sunday = 7.
        let weekday = Calendar.current.component(.weekday, from: d)
        let index = (weekday + 5) % 7
        let names = Array("一二三四五六日")
        return "周" + String(names[index])
    }

    static func displayWithWeek(_ date: String) -> String {
        "\(displayDate(date)) \(weekday(date))"
    }

    static func shortLabel(_ date: String) -> String {
        guard let d = parseDate(date) else { return date }
        let c = Calendar.current.dateComponents([.month, .day], from: d)
        return "\(c.month ?? 0)/\(c.day ?? 0)"
    }

    static func isToday(_ date: String) -> Bool { date == today }

    static func minutesOfTime(_ time: String?) -> Int? {
        guard let raw = time?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else { return nil }
        let parts = raw.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let h = Int(parts[0]), let m = Int(parts[1]),
              (0...23).contains(h), (0...59).contains(m)
        else { return nil }
        return h * 60 + m
    }

    /// 跨天时间差：22:00 → 07:10 返回 550。
    static func durationMinutes(start: String?, end: String?) -> Int? {
        guard let s = minutesOfTime(start), let e = minutesOfTime(end) else { return nil }
        var d = e - s
        if d < 0 { d += 24 * 60 }
        return d
    }

    static func durationText(_ minutes: Int?) -> String {
        guard let minutes, minutes > 0 else { return "—" }
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 && m > 0 { return "\(h)小时\(m)分" }
        if h > 0 { return "\(h)小时" }
        return "\(m)分钟"
    }

    static func hourText(_ hours: Double?) -> String {
        guard let hours, hours > 0 else { return "—" }
        return String(format: "%.1f 小时", hours)
    }

    static func daysBetween(from: String, to: String) -> [String] {
        guard let start = parseDate(from), let end = parseDate(to) else { return [] }
        var result: [String] = []
        var current = start
        while current <= end {
            result.append(isoString(from: current))
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: current) else { break }
            current = next
            if result.count > 400 { break }
        }
        return result
    }

    static func lastNDays(end: String, n: Int) -> [String] {
        daysBetween(from: shift(end, -(n - 1)), to: end)
    }

    /// 周一 → 周日
    static func weekRange(_ date: String) -> (from: String, to: String) {
        guard let d = parseDate(date) else { return (date, date) }
        let weekday = Calendar.current.component(.weekday, from: d)
        let mondayOffset = -((weekday + 5) % 7)
        guard let monday = Calendar.current.date(byAdding: .day, value: mondayOffset, to: d),
              let sunday = Calendar.current.date(byAdding: .day, value: 6, to: monday)
        else { return (date, date) }
        return (isoString(from: monday), isoString(from: sunday))
    }

    static func inRange(_ date: String, from: String, to: String) -> Bool {
        date >= from && date <= to
    }
}
