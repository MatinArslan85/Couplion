import Foundation
import UIKit

/// Uploads memory photos to the private `memory-media` bucket (`<couple_id>/<uuid>.jpg`) and loads them back through
/// short-lived signed URLs. Same pattern as `ChatMediaService`; decoded images are cached in memory only.
/// Never logs URLs, tokens or object paths.
final class MemoryMediaService {
    private let client: SupabaseClient
    private let uploadSession: URLSession
    private let downloadSession: URLSession
    private let bucket = "memory-media"
    private let images = NSCache<NSString, UIImage>()
    private var signed: [String: (url: URL, refreshAt: Date)] = [:]
    private static let ttl = 3600

    init(client: SupabaseClient) {
        self.client = client
        let up = URLSessionConfiguration.ephemeral
        up.timeoutIntervalForRequest = 60; up.timeoutIntervalForResource = 300; up.urlCache = nil
        uploadSession = URLSession(configuration: up)
        let down = URLSessionConfiguration.ephemeral
        down.timeoutIntervalForRequest = 30; down.timeoutIntervalForResource = 120; down.urlCache = nil
        downloadSession = URLSession(configuration: down)
    }

    nonisolated static func objectPath(coupleID: UUID, id: UUID) -> String {
        "\(coupleID.uuidString.lowercased())/\(id.uuidString.lowercased()).jpg"
    }

    func upload(fileURL: URL, path: String, mime: String) async throws {
        do { try await uploadOnce(fileURL: fileURL, path: path, mime: mime) }
        catch let e as AppError where e.code == "HTTP_401" {
            guard await client.refreshAfterUnauthorized() else { throw AppError.sessionExpired }
            try await uploadOnce(fileURL: fileURL, path: path, mime: mime)
        }
    }

    private func uploadOnce(fileURL: URL, path: String, mime: String) async throws {
        let token = try await client.bearerToken()
        guard let url = URL(string: AppConfig.supabaseURL.absoluteString + "/storage/v1/object/\(bucket)/\(path)") else { throw AppError.generic }
        var req = URLRequest(url: url, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue(AppConfig.supabasePublishableKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(mime, forHTTPHeaderField: "Content-Type")
        req.setValue("max-age=3600", forHTTPHeaderField: "Cache-Control")
        req.setValue("false", forHTTPHeaderField: "x-upsert")
        let data: Data, response: URLResponse
        do { (data, response) = try await uploadSession.upload(for: req, fromFile: fileURL) }
        catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            switch e.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: throw AppError.offline
            case .timedOut: throw AppError.timeout
            default: throw AppError.uploadFailed
            }
        } catch { throw AppError.uploadFailed }
        guard let http = response as? HTTPURLResponse else { throw AppError.uploadFailed }
        switch http.statusCode {
        case 200..<300, 409: return
        case 401: throw AppError(code: "HTTP_401", message: AppError.sessionExpired.message)
        case 403: throw AppError.mediaForbidden
        case 413: throw AppError.imageTooLarge
        case 429: throw AppError.rateLimited
        case 400:
            if let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
               (obj["statusCode"] as? String) == "409" || (obj["statusCode"] as? Int) == 409 { return }
            throw AppError.uploadFailed
        case 500...599: throw AppError.server
        default: throw AppError.uploadFailed
        }
    }

    /// Best-effort cleanup of an object that never got a `memory_media` row (the storage policy allows deleting only those).
    func discard(path: String) async {
        _ = try? await client.send("DELETE", "/storage/v1/object/\(bucket)/\(path)")
    }

    private struct SignParams: Encodable { let expiresIn: Int }
    private struct SignResult: Decodable { let signedURL: String }

    private func signedURL(for path: String, force: Bool) async throws -> URL {
        if !force, let c = signed[path], c.refreshAt > Date() { return c.url }
        let result = try await client.send("POST", "/storage/v1/object/sign/\(bucket)/\(path)",
                                           body: SignParams(expiresIn: Self.ttl), as: SignResult.self)
        let rel = result.signedURL.hasPrefix("/storage/v1") ? result.signedURL : "/storage/v1" + result.signedURL
        guard let url = URL(string: AppConfig.supabaseURL.absoluteString + rel) else { throw AppError.decoding }
        signed[path] = (url, Date().addingTimeInterval(TimeInterval(Self.ttl - 300)))
        return url
    }

    func image(for path: String) async throws -> UIImage {
        if let img = images.object(forKey: path as NSString) { return img }
        var force = false
        while true {
            let url = try await signedURL(for: path, force: force)
            do {
                let (data, response) = try await downloadSession.data(from: url)
                guard let http = response as? HTTPURLResponse else { throw AppError.server }
                if [400, 401, 403].contains(http.statusCode), !force { force = true; continue }
                guard (200..<300).contains(http.statusCode), let img = UIImage(data: data) else { throw AppError.server }
                images.setObject(img, forKey: path as NSString)
                return img
            } catch let e as URLError {
                if e.code == .cancelled { throw CancellationError() }
                throw e.code == .notConnectedToInternet ? AppError.offline : AppError.server
            }
        }
    }

    func clearCache() { images.removeAllObjects(); signed.removeAll() }
}
