import Foundation

enum ZipError: LocalizedError {
    case invalidArchive
    case unsupported(String)
    case tooLarge
    case io(String)

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "压缩包已损坏或格式不支持"
        case .unsupported(let detail): return "压缩包包含不支持的条目：\(detail)"
        case .tooLarge: return "压缩包过大"
        case .io(let detail): return "读写压缩包失败：\(detail)"
        }
    }
}

enum ZipPayload {
    case data(Data)
    case file(URL)
}

struct ZipSource {
    let name: String
    let payload: ZipPayload
    let compress: Bool

    init(name: String, data: Data, compress: Bool) {
        self.name = name
        self.payload = .data(data)
        self.compress = compress
    }

    init(name: String, fileURL: URL, compress: Bool) {
        self.name = name
        self.payload = .file(fileURL)
        self.compress = compress
    }

    func load() throws -> Data {
        switch payload {
        case .data(let data):
            return data
        case .file(let url):
            return try Data(contentsOf: url, options: [.mappedIfSafe])
        }
    }
}

enum ZipWriter {
    static func write(_ sources: [ZipSource], to url: URL) throws {
        let fileManager = FileManager.default
        try? fileManager.removeItem(at: url)
        guard fileManager.createFile(atPath: url.path, contents: nil) else {
            throw ZipError.io("无法创建 \(url.lastPathComponent)")
        }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }

        var offset: UInt64 = 0
        var central = Data()
        var centralCount = 0
        let (dosTime, dosDate) = dosDateTime()

        for source in sources {
            guard isSafeName(source.name) else {
                throw ZipError.unsupported("非法文件名 \(source.name)")
            }
            let nameData = Data(source.name.utf8)
            let original = try source.load()
            guard nameData.count <= Int(UInt16.max), original.count <= Int(UInt32.max) else {
                throw ZipError.tooLarge
            }

            var payload = original
            var method: UInt16 = 0
            if source.compress, !original.isEmpty {
                let compressed = try deflate(original)
                if compressed.count < original.count {
                    payload = compressed
                    method = 8
                }
            }

            let crc = crc32(original)
            var local = Data()
            local.appendLE(UInt32(0x04034b50))
            local.appendLE(UInt16(20))
            local.appendLE(UInt16(0x0800))
            local.appendLE(method)
            local.appendLE(dosTime)
            local.appendLE(dosDate)
            local.appendLE(crc)
            local.appendLE(UInt32(payload.count))
            local.appendLE(UInt32(original.count))
            local.appendLE(UInt16(nameData.count))
            local.appendLE(UInt16(0))
            local.append(nameData)

            try handle.write(contentsOf: local)
            try handle.write(contentsOf: payload)

            central.appendLE(UInt32(0x02014b50))
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(0x0800))
            central.appendLE(method)
            central.appendLE(dosTime)
            central.appendLE(dosDate)
            central.appendLE(crc)
            central.appendLE(UInt32(payload.count))
            central.appendLE(UInt32(original.count))
            central.appendLE(UInt16(nameData.count))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt32(0))
            central.appendLE(UInt32(offset))
            central.append(nameData)

            offset += UInt64(local.count + payload.count)
            centralCount += 1
        }

        guard centralCount <= Int(UInt16.max), central.count <= Int(UInt32.max),
              offset <= UInt64(UInt32.max) else {
            throw ZipError.tooLarge
        }

        var eocd = Data()
        eocd.appendLE(UInt32(0x06054b50))
        eocd.appendLE(UInt16(0))
        eocd.appendLE(UInt16(0))
        eocd.appendLE(UInt16(centralCount))
        eocd.appendLE(UInt16(centralCount))
        eocd.appendLE(UInt32(central.count))
        eocd.appendLE(UInt32(offset))
        eocd.appendLE(UInt16(0))

        try handle.write(contentsOf: central)
        try handle.write(contentsOf: eocd)
    }

    // MARK: - helpers

    static func isSafeName(_ name: String) -> Bool {
        guard !name.isEmpty, !name.hasPrefix("/"), !name.contains("\\") else { return false }
        return !name.split(separator: "/").contains("..")
    }

    private static func dosDateTime() -> (UInt16, UInt16) {
        let c = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second], from: Date()
        )
        let year = max(1980, c.year ?? 1980)
        let yearBits = UInt16((year - 1980) << 9)
        let monthBits = UInt16((c.month ?? 1) << 5)
        let dayBits = UInt16(c.day ?? 1)
        let hourBits = UInt16((c.hour ?? 0) << 11)
        let minuteBits = UInt16((c.minute ?? 0) << 5)
        let secondBits = UInt16((c.second ?? 0) / 2)
        return (hourBits | minuteBits | secondBits, yearBits | monthBits | dayBits)
    }

    private static func crc32(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { raw -> UInt32 in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return cola_crc32(base, data.count)
        }
    }

    private static func deflate(_ data: Data) throws -> Data {
        var outLen = 0
        let pointer = data.withUnsafeBytes { raw -> UnsafeMutablePointer<UInt8>? in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return nil }
            return cola_deflate_raw(base, data.count, &outLen)
        }
        guard let pointer else { throw ZipError.unsupported("deflate 失败") }
        defer { cola_free(pointer) }
        return Data(bytes: pointer, count: outLen)
    }
}

final class ZipReader {
    struct Entry {
        let name: String
        let method: UInt16
        let crc: UInt32
        let compressedSize: Int
        let uncompressedSize: Int
        let localOffset: Int
    }

    private let data: Data
    let entries: [Entry]

    init(url: URL, maxTotalBytes: Int = 2 * 1024 * 1024 * 1024) throws {
        data = try Data(contentsOf: url, options: [.mappedIfSafe])
        entries = try Self.parse(data)
        let total = entries.reduce(0) { $0 + $1.uncompressedSize }
        if total > maxTotalBytes { throw ZipError.tooLarge }
    }

    var files: [Entry] { entries.filter { !$0.name.hasSuffix("/") } }

    func data(for entry: Entry) throws -> Data {
        let local = entry.localOffset
        guard local >= 0, local + 30 <= data.count,
              Self.readU32(data, local) == 0x04034b50 else {
            throw ZipError.invalidArchive
        }
        let nameLength = Int(Self.readU16(data, local + 26))
        let extraLength = Int(Self.readU16(data, local + 28))
        let start = local + 30 + nameLength + extraLength
        guard start >= 0, entry.compressedSize >= 0,
              start + entry.compressedSize <= data.count else {
            throw ZipError.invalidArchive
        }

        let payload = data.subdata(in: start..<(start + entry.compressedSize))
        let output: Data
        switch entry.method {
        case 0:
            output = payload
        case 8:
            output = try Self.inflate(payload)
        default:
            throw ZipError.unsupported("压缩方式 \(entry.method)")
        }

        guard output.count == entry.uncompressedSize else { throw ZipError.invalidArchive }
        let actual = output.withUnsafeBytes { raw -> UInt32 in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return cola_crc32(base, output.count)
        }
        guard actual == entry.crc else { throw ZipError.invalidArchive }
        return output
    }

    // MARK: - parsing

    private static func parse(_ data: Data) throws -> [Entry] {
        guard data.count >= 22 else { throw ZipError.invalidArchive }

        let lowest = max(0, data.count - 22 - 65535)
        var eocd = -1
        var cursor = data.count - 22
        while cursor >= lowest {
            if readU32(data, cursor) == 0x06054b50 {
                eocd = cursor
                break
            }
            cursor -= 1
        }
        guard eocd >= 0, eocd + 22 <= data.count else { throw ZipError.invalidArchive }

        let count = Int(readU16(data, eocd + 10))
        let centralSize = Int(readU32(data, eocd + 12))
        let centralOffset = Int(readU32(data, eocd + 16))
        guard centralOffset >= 0, centralSize >= 0,
              centralOffset + centralSize <= data.count else {
            throw ZipError.invalidArchive
        }

        var result: [Entry] = []
        var p = centralOffset
        for _ in 0..<count {
            guard p >= 0, p + 46 <= data.count,
                  readU32(data, p) == 0x02014b50 else {
                throw ZipError.invalidArchive
            }
            let method = readU16(data, p + 10)
            let crc = readU32(data, p + 16)
            let compressed = Int(readU32(data, p + 20))
            let uncompressed = Int(readU32(data, p + 24))
            let nameLength = Int(readU16(data, p + 28))
            let extraLength = Int(readU16(data, p + 30))
            let commentLength = Int(readU16(data, p + 32))
            let localOffset = Int(readU32(data, p + 42))

            let nameStart = p + 46
            guard nameStart + nameLength <= data.count else { throw ZipError.invalidArchive }
            let nameData = data.subdata(in: nameStart..<(nameStart + nameLength))
            guard let name = String(data: nameData, encoding: .utf8),
                  ZipWriter.isSafeName(name) || name.hasSuffix("/") else {
                throw ZipError.unsupported("非法条目名")
            }

            result.append(
                Entry(
                    name: name,
                    method: method,
                    crc: crc,
                    compressedSize: compressed,
                    uncompressedSize: uncompressed,
                    localOffset: localOffset
                )
            )
            p = nameStart + nameLength + extraLength + commentLength
        }
        return result
    }

    private static func readU16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readU32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    private static func inflate(_ payload: Data) throws -> Data {
        var outLen = 0
        let pointer = payload.withUnsafeBytes { raw -> UnsafeMutablePointer<UInt8>? in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return nil }
            return cola_inflate_raw(base, payload.count, &outLen)
        }
        guard let pointer else { throw ZipError.invalidArchive }
        defer { cola_free(pointer) }
        return Data(bytes: pointer, count: outLen)
    }
}

private extension Data {
    mutating func appendLE(_ value: UInt16) {
        append(UInt8(truncatingIfNeeded: value))
        append(UInt8(truncatingIfNeeded: value >> 8))
    }

    mutating func appendLE(_ value: UInt32) {
        append(UInt8(truncatingIfNeeded: value))
        append(UInt8(truncatingIfNeeded: value >> 8))
        append(UInt8(truncatingIfNeeded: value >> 16))
        append(UInt8(truncatingIfNeeded: value >> 24))
    }
}
