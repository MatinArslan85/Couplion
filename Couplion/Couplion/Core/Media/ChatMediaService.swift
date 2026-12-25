import Foundation

/// Uploads chat media to the private `chat-media` bucket, hands out short-lived signed URLs and keeps a
/// download cache in Caches (never Documents).
///
/// Never logs URLs, tokens or object paths. Signed URLs are cached in memory only.
final class ChatMediaService {
    private let client: SupabaseClient
    private let uploadSession: URLSession
    private let downloadSession: URLSession
    private let bucket: String

    private struct CachedURL { let url: URL; let refreshAt: Date }
    private var signedCache: [String: CachedURL] = [:]
    private var inFlight: [String: Task<URL, Error>] = [:]

    /// Signed URL lifetime requested from the server, and how early we stop reusing one.
    private static let ttl = 3600
    private static let safetyMargin: TimeInterval = 300

    init(client: SupabaseClient, bucket: String = "chat-media") {
        self.client = client
        self.bucket = bucket
        let up = URLSessionConfiguration.ephemeral
        up.timeoutIntervalForRequest = 60
        up.timeoutIntervalForResource = 600
        up.waitsForConnectivity = false
        up.urlCache = nil
        uploadSession = URLSession(configuration: up)
        let down = URLSessionConfiguration.ephemeral
        down.timeoutIntervalForRequest = 30
        down.timeoutIntervalForResource = 300
        down.urlCache = nil
        downloadSession = URLSession(configuration: down)
    }

    // MARK: Paths (deterministic from the client message id, so a retry reuses the same object)

    nonisolated static func objectPath(coupleID: UUID, clientMessageID: UUID, fileExtension: String) -> String {
        "\(coupleID.uuidString.lowercased())/\(clientMessageID.uuidString.lowercased()).\(fileExtension)"
    }

    nonisolated static func thumbnailPath(coupleID: UUID, clientMessageID: UUID) -> String {
        "\(coupleID.uuidString.lowercased())/\(clientMessageID.uuidString.lowercased())_thumb.jpg"
    }

    // MARK: Upload

    /// Idempotent: an object that already exists (409) counts as uploaded.
    func upload(fileURL: URL, path: String, mime: String, progress: @escaping @Sendable (Double) -> Void) async throws {
        do {
            try await uploadOnce(fileURL: fileURL, path: path, mime: mime, progress: progress)
        } catch let e as AppError where e.code == "HTTP_401" {
            guard await client.refreshAfterUnauthorized() else { throw AppError.sessionExpired }
            do { try await uploadOnce(fileURL: fileURL, path: path, mime: mime, progress: progress) }
            catch let e2 as AppError where e2.code == "HTTP_401" { throw AppError.sessionExpired }
        }
    }

    private func uploadOnce(fileURL: URL, path: String, mime: String, progress: @escaping @Sendable (Double) -> Void) async throws {
        let token = try await client.bearerToken()
        guard let url = URL(string: AppConfig.supabaseURL.absoluteString + "/storage/v1/object/\(bucket)/\(path)") else {
            throw AppError.generic
        }
        var req = URLRequest(url: url, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue(AppConfig.supabasePublishableKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(mime, forHTTPHeaderField: "Content-Type")
        req.setValue("max-age=3600", forHTTPHeaderField: "Cache-Control")
        req.setValue("false", forHTTPHeaderField: "x-upsert")

        let data: Data, response: URLResponse
        do {
            (data, response) = try await uploadSession.upload(for: req, fromFile: fileURL, delegate: UploadProgressDelegate(onProgress: progress))
        } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            switch e.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff,
                 .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: throw AppError.offline
            case .timedOut: throw AppError.timeout
            default: throw AppError.uploadFailed
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch { throw AppError.uploadFailed }

        guard let http = response as? HTTPURLResponse else { throw AppError.uploadFailed }
        switch http.statusCode {
        case 200..<300, 409: progress(1); return
        case 401: throw AppError(code: "HTTP_401", message: AppError.sessionExpired.message)
        case 403: throw AppError.mediaForbidden
        case 413: throw AppError.videoTooLarge
        case 429: throw AppError.rateLimited
        case 400:
            // Storage sometimes reports "already exists" as HTTP 400 with statusCode "409".
            if Self.isDuplicate(data) { progress(1); return }
            throw AppError.uploadFailed
        case 500...599: throw AppError.server
        default: throw AppError.uploadFailed
        }
    }

    private nonisolated static func isDuplicate(_ data: Data) -> Bool {
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return false }
        if let code = obj["statusCode"] as? String, code == "409" { return true }
        if let code = obj["statusCode"] as? Int, code == 409 { return true }
        return (obj["error"] as? String)?.lowercased() == "duplicate"
    }

    // MARK: Signed URLs

    private struct SignParams: Encodable { let expiresIn: Int }
    private struct SignResult: Decodable { let signedURL: String }

    func signedURL(for path: String, forceRefresh: Bool = false) async throws -> URL {
        if !forceRefresh, let c = signedCache[path], c.refreshAt > Date() { return c.url }
        let result = try await client.send("POST", "/storage/v1/object/sign/\(bucket)/\(path)",
                                           body: SignParams(expiresIn: Self.ttl), as: SignResult.self)
        let base = AppConfig.supabaseURL.absoluteString
        let rel = result.signedURL.hasPrefix("/storage/v1") ? result.signedURL : "/storage/v1" + result.signedURL
        guard let url = URL(string: base + rel) else { throw AppError.decoding }
        signedCache[path] = CachedURL(url: url, refreshAt: Date().addingTimeInterval(TimeInterval(Self.ttl) - Self.safetyMargin))
        return url
    }

    // MARK: Download cache

    private nonisolated static var cacheDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("ChatMedia", isDirectory: true)
    }

    private nonisolated static func cacheFile(for path: String) -> URL {
        cacheDirectory.appendingPathComponent(path.replacingOccurrences(of: "/", with: "_"))
    }

    func cachedFile(for path: String) -> URL? {
        let f = Self.cacheFile(for: path)
        return FileManager.default.fileExists(atPath: f.path) ? f : nil
    }

    /// Local file for a stored object, downloading into Caches on first use. Concurrent callers share one download.
    func localFile(for path: String) async throws -> URL {
        if let f = cachedFile(for: path) { return f }
        if let existing = inFlight[path] { return try await existing.value }
        let task = Task { [weak self] () -> URL in
            guard let self else { throw AppError.generic }
            return try await self.download(path: path)
        }
        inFlight[path] = task
        defer { inFlight[path] = nil }
        return try await task.value
    }

    private func download(path: String) async throws -> URL {
        do { return try await downloadOnce(path: path, forceRefresh: false) }
        catch let e as AppError where e.code == "DOWNLOAD_EXPIRED" { return try await downloadOnce(path: path, forceRefresh: true) }
    }

    private func downloadOnce(path: String, forceRefresh: Bool) async throws -> URL {
        let url = try await signedURL(for: path, forceRefresh: forceRefresh)
        let tmp: URL, response: URLResponse
        do { (tmp, response) = try await downloadSession.download(from: url) }
        catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw e.code == .notConnectedToInternet ? AppError.offline : AppError.server
        } catch is CancellationError { throw CancellationError() }
        catch { throw AppError.server }

        guard let http = response as? HTTPURLResponse else { throw AppError.server }
        guard (200..<300).contains(http.statusCode) else {
            try? FileManager.default.removeItem(at: tmp)
            if (http.statusCode == 400 || http.statusCode == 401 || http.statusCode == 403) && !forceRefresh {
                throw AppError(code: "DOWNLOAD_EXPIRED", message: AppError.server.message)
            }
            throw AppError.server
        }
        let fm = FileManager.default
        try? fm.createDirectory(at: Self.cacheDirectory, withIntermediateDirectories: true)
        let dest = Self.cacheFile(for: path)
        try? fm.removeItem(at: dest)
        do { try fm.moveItem(at: tmp, to: dest) } catch { throw AppError.generic }
        return dest
    }

    /// Sign-out / unpair: forget URLs and delete downloaded media.
    func clearCache() {
        signedCache.removeAll()
        inFlight.values.forEach { $0.cancel() }
        inFlight.removeAll()
        try? FileManager.default.removeItem(at: Self.cacheDirectory)
    }
}

/// Reports upload progress for a single task. Not isolated: URLSession calls it on its own queue.
private nonisolated final class UploadProgressDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let onProgress: @Sendable (Double) -> Void
    init(onProgress: @escaping @Sendable (Double) -> Void) { self.onProgress = onProgress }
    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                    totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        onProgress(min(1, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
    }
}
