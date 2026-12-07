import Foundation

struct SyncState: Decodable, Equatable {
    let revision: Int
    let sha256: String?
    let dataBytes: Int
    let receivedAt: Int64
    let clientExportedAt: Int64
    let deviceId: String
    let deviceName: String
    let recordCount: Int
    let primaryDeviceId: String
    let primaryDeviceName: String
    let images: [String]
    let imageCount: Int
}

struct ImagesResult: Decodable {
    struct Rejected: Decodable {
        let name: String
        let reason: String
    }

    let accepted: [String]
    let skipped: [String]
    let rejected: [Rejected]
}

enum SyncError: LocalizedError, Equatable {
    case config
    case network(String)
    case unauthorized
    case notPrimary(String)
    case conflict(SyncState?)
    case notFound
    case tooLarge
    case http(Int)
    case invalidData

    var errorDescription: String? {
        switch self {
        case .config: return "请先填写服务器地址和 Token"
        case .network(let detail): return "网络错误：\(detail)"
        case .unauthorized: return "Token 不正确"
        case .notPrimary(let name):
            return name.isEmpty
                ? "本机不是云端主设备，不能上传"
                : "云端主设备是「\(name)」，本机已切换为只读"
        case .conflict: return "云端数据冲突，请先选择「从云端恢复」或「以本机覆盖云端」"
        case .notFound: return "云端还没有备份数据"
        case .tooLarge: return "数据或照片过大"
        case .http(let code): return "服务器返回错误（HTTP \(code)）"
        case .invalidData: return "服务器返回的数据无法解析"
        }
    }
}

final class SyncAPI {
    let baseUrl: String
    let token: String
    private let session: URLSession

    init(baseUrl: String, token: String) {
        self.baseUrl = SyncSettings.normalize(baseUrl)
        self.token = token
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 300
        configuration.waitsForConnectivity = false
        session = URLSession(configuration: configuration)
    }

    // MARK: - 接口

    func state() async throws -> SyncState {
        let request = makeRequest("/api/v1/state", method: "GET")
        let (data, _) = try await perform(request)
        return try decode(data)
    }

    func uploadData(
        _ body: Data,
        baseRevision: Int?,
        deviceId: String,
        deviceName: String
    ) async throws -> SyncState {
        var request = makeRequest("/api/v1/data", method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(deviceId, forHTTPHeaderField: "X-Device-Id")
        request.setValue(encodedHeader(deviceName), forHTTPHeaderField: "X-Device-Name")
        if let baseRevision {
            request.setValue(String(baseRevision), forHTTPHeaderField: "X-Base-Revision")
        }
        request.httpBody = body
        let (data, _) = try await perform(request)
        return try decode(data)
    }

    func uploadImages(
        _ files: [(name: String, data: Data)],
        deviceId: String,
        deviceName: String
    ) async throws -> ImagesResult {
        let boundary = "cola-" + UUID().uuidString
        var body = Data()
        for file in files {
            body.append(utf8("--\(boundary)\r\n"))
            body.append(utf8("Content-Disposition: form-data; name=\"files\"; filename=\"\(file.name)\"\r\n"))
            body.append(utf8("Content-Type: image/jpeg\r\n\r\n"))
            body.append(file.data)
            body.append(utf8("\r\n"))
        }
        body.append(utf8("--\(boundary)--\r\n"))

        var request = makeRequest("/api/v1/images", method: "POST")
        request.setValue(
            "multipart/form-data; boundary=\(boundary)",
            forHTTPHeaderField: "Content-Type"
        )
        request.setValue(deviceId, forHTTPHeaderField: "X-Device-Id")
        request.setValue(encodedHeader(deviceName), forHTTPHeaderField: "X-Device-Name")
        request.httpBody = body

        let (data, _) = try await perform(request)
        return try decode(data)
    }

    /// 下载整包到目标文件，返回云端 revision 与缺失照片数量。
    func downloadBackup(to destination: URL) async throws -> (revision: Int, imagesMissing: Int) {
        let request = makeRequest("/api/v1/backup.zip", method: "GET")
        let tempURL: URL
        let response: URLResponse
        do {
            (tempURL, response) = try await session.download(for: request)
        } catch {
            throw SyncError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw SyncError.invalidData }

        if !(200..<300).contains(http.statusCode) {
            let body = (try? Data(contentsOf: tempURL)) ?? Data()
            throw error(for: http.statusCode, body: body)
        }

        try? FileManager.default.removeItem(at: destination)
        do {
            try FileManager.default.moveItem(at: tempURL, to: destination)
        } catch {
            throw SyncError.network("无法保存下载文件")
        }
        let revision = Int(http.value(forHTTPHeaderField: "X-Snapshot-Revision") ?? "") ?? 0
        let missing = Int(http.value(forHTTPHeaderField: "X-Images-Missing") ?? "") ?? 0
        return (revision, missing)
    }

    // MARK: - 请求与错误

    private func makeRequest(_ path: String, method: String) -> URLRequest {
        let url = URL(string: baseUrl + path) ?? URL(string: "http://invalid")!
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw SyncError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw SyncError.invalidData }
        guard (200..<300).contains(http.statusCode) else {
            throw error(for: http.statusCode, body: data)
        }
        return (data, http)
    }

    private func error(for status: Int, body: Data) -> SyncError {
        switch status {
        case 401:
            return .unauthorized
        case 403:
            let payload = try? JSONDecoder().decode(NotPrimaryBody.self, from: body)
            return .notPrimary(payload?.primaryDeviceName ?? "")
        case 404:
            return .notFound
        case 409:
            let payload = try? JSONDecoder().decode(ConflictBody.self, from: body)
            return .conflict(payload?.server)
        case 413:
            return .tooLarge
        default:
            return .http(status)
        }
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw SyncError.invalidData
        }
    }

    private func encodedHeader(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
        return encoded.replacingOccurrences(of: "%20", with: "+")
    }

    private func utf8(_ string: String) -> Data {
        Data(string.utf8)
    }

    private struct NotPrimaryBody: Decodable {
        let primaryDeviceName: String?
    }

    private struct ConflictBody: Decodable {
        let server: SyncState?
    }
}
