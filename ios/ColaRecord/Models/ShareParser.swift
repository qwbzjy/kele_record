import Foundation

enum ShareParser {
    struct Result {
        let url: String
        let title: String
        let platform: String
    }

    private static let urlPattern = "https?://[^\\s，。！？、；：\"'（）【】<>]+"
    private static let trailingPunctuation = CharacterSet(charactersIn: "，。！？、；：\"'（）【】<>.,;:!?)]}")

    static func parse(_ text: String) -> Result {
        let urls = matches(pattern: urlPattern, in: text)
        let url = urls.first.map { trimTrailingPunctuation($0) } ?? ""
        if url.isEmpty {
            return Result(url: "", title: "", platform: "其他")
        }

        var remainder = text
        for match in urls {
            remainder = remainder.replacingOccurrences(of: match, with: " ")
        }
        let title = normalizedTitle(remainder, url: url)
        return Result(url: url, title: title, platform: platform(for: url))
    }

    static func platform(for url: String) -> String {
        let lower = url.lowercased()
        if lower.contains("xhslink") || lower.contains("xiaohongshu") { return "小红书" }
        if lower.contains("douyin") || lower.contains("iesdouyin") { return "抖音" }
        if lower.contains("weixin.qq.com") || lower.contains("channels.weixin")
            || lower.contains("weishi") || lower.contains("wxapp") {
            return "微信视频"
        }
        return "其他"
    }

    static func normalizeURL(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return trimmed
        }
        return "https://" + trimmed
    }

    private static func matches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range, in: text).map { String(text[$0]) }
        }
    }

    private static func trimTrailingPunctuation(_ value: String) -> String {
        var result = value
        while let last = result.unicodeScalars.last, trailingPunctuation.contains(last) {
            result.removeLast()
        }
        return result
    }

    private static func normalizedTitle(_ text: String, url: String) -> String {
        var cleaned = text
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
        while cleaned.contains("  ") {
            cleaned = cleaned.replacingOccurrences(of: "  ", with: " ")
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned = trimTrailingPunctuation(cleaned)

        if cleaned.isEmpty {
            if let host = URL(string: url)?.host, !host.isEmpty {
                return host
            }
            return "未命名链接"
        }
        if cleaned.count > 120 {
            return String(cleaned.prefix(120))
        }
        return cleaned
    }
}
