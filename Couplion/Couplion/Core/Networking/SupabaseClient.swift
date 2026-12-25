import Foundation

/// Supplies bearer tokens to the client and handles 401 recovery (implemented by AuthService).
protocol AccessTokenSource: AnyObject {
    /// A currently valid access token, refreshing first if it is about to expire. nil = signed out.
    func currentAccessToken() async -> String?
    /// Called after a 401. Returns true when a fresh token is available and the request may be retried once.
    func refreshAfterUnauthorized() async -> Bool
}

/// Minimal URLSession-based Supabase REST client (no third-party packages).
/// Never logs tokens, passwords, invite tokens or request/response bodies.
final class SupabaseClient {
    weak var tokenSource: AccessTokenSource?
    private let session: URLSession

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = AppConfig.requestTimeout
        cfg.timeoutIntervalForResource = AppConfig.requestTimeout * 2
        cfg.waitsForConnectivity = false
        cfg.urlCache = nil
        session = URLSession(configuration: cfg)
    }

    // MARK: Coding

    nonisolated static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    nonisolated static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            if let date = ServerDate.parse(s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date"))
        }
        return d
    }()

    // MARK: Raw auth access (used by the media uploader, which needs its own URLSession for progress)

    /// A currently valid access token. Never log it.
    func bearerToken() async throws -> String {
        guard let token = await tokenSource?.currentAccessToken() else { throw AppError.unauthorized }
        return token
    }

    /// Refresh after a 401; true when a retry is worthwhile.
    func refreshAfterUnauthorized() async -> Bool { await tokenSource?.refreshAfterUnauthorized() ?? false }

    // MARK: Requests

    @discardableResult
    func send(_ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable)? = nil,
              headers: [String: String] = [:], authenticated: Bool = true) async throws -> Data {
        do {
            return try await perform(method, path, query, body, headers, authenticated)
        } catch let e as AppError where e.code == "HTTP_401" && authenticated {
            // Single retry after a token refresh.
            if let src = tokenSource, await src.refreshAfterUnauthorized() {
                do { return try await perform(method, path, query, body, headers, authenticated) }
                catch let e2 as AppError where e2.code == "HTTP_401" { throw AppError.sessionExpired }
            }
            throw AppError.sessionExpired
        }
    }

    func send<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable)? = nil,
                            headers: [String: String] = [:], authenticated: Bool = true, as type: T.Type) async throws -> T {
        let data = try await send(method, path, query: query, body: body, headers: headers, authenticated: authenticated)
        do { return try Self.decoder.decode(T.self, from: data) }
        catch { throw AppError.decoding }
    }

    func rpc<T: Decodable>(_ name: String, params: (any Encodable)? = nil, as type: T.Type) async throws -> T {
        let body: any Encodable = params ?? EmptyBody()
        return try await send("POST", "/rest/v1/rpc/\(name)", body: body, as: type)
    }

    private func perform(_ method: String, _ path: String, _ query: [URLQueryItem], _ body: (any Encodable)?,
                         _ headers: [String: String], _ authenticated: Bool) async throws -> Data {
        guard var comps = URLComponents(url: AppConfig.supabaseURL, resolvingAgainstBaseURL: false) else { throw AppError.generic }
        comps.path = path
        comps.queryItems = query.isEmpty ? nil : query
        guard let url = comps.url else { throw AppError.generic }

        var req = URLRequest(url: url, timeoutInterval: AppConfig.requestTimeout)
        req.httpMethod = method
        req.setValue(AppConfig.supabasePublishableKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if authenticated, let token = await tokenSource?.currentAccessToken() {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else if authenticated {
            throw AppError.unauthorized
        }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            do { req.httpBody = try Self.encoder.encode(AnyEncodable(body)) } catch { throw AppError.generic }
        }
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }

        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: req) }
        catch let e as URLError { throw Self.map(e) }
        catch is CancellationError { throw CancellationError() }
        catch { throw AppError.generic }

        guard let http = response as? HTTPURLResponse else { throw AppError.generic }
        guard (200..<300).contains(http.statusCode) else { throw Self.mapHTTP(status: http.statusCode, body: data) }
        return data
    }

    // MARK: Error mapping (never surfaces raw server text)

    private nonisolated static func map(_ e: URLError) -> AppError {
        switch e.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .offline
        case .timedOut: return .timeout
        case .cancelled: return .generic
        default: return .server
        }
    }

    private struct ErrorBody: Decodable {
        var code: String?       // PostgREST SQLSTATE or numeric status (Auth)
        var errorCode: String?  // Supabase Auth stable code
        var error: String?
    }

    private nonisolated static func mapHTTP(status: Int, body: Data) -> AppError {
        let parsed = (try? JSONDecoder.snake.decode(ErrorBody.self, from: body)) ?? ErrorBody()
        let authCode = parsed.errorCode ?? ""
        let pgCode: String = {
            if let c = parsed.code, c.count == 5 { return c }
            return ""
        }()

        switch authCode {
        case "invalid_credentials":
            return AppError(code: "INVALID_CREDENTIALS", message: L("That email and password don't match. Please try again."))
        case "email_not_confirmed":
            return AppError(code: "EMAIL_NOT_CONFIRMED", message: L("Please confirm your email first. Check your inbox for the link."))
        case "user_already_exists", "email_exists":
            return AppError(code: "EMAIL_EXISTS", message: L("We couldn't create that account. Try logging in instead."))
        case "weak_password":
            return AppError(code: "WEAK_PASSWORD", message: L("Please choose a stronger password (at least 8 characters)."))
        case "over_request_rate_limit", "over_email_send_rate_limit", "over_sms_send_rate_limit":
            return .rateLimited
        case "refresh_token_not_found", "refresh_token_already_used", "session_not_found", "session_expired", "bad_jwt":
            return AppError(code: "REFRESH_INVALID", message: AppError.sessionExpired.message)
        case "signup_disabled":
            return AppError(code: "SIGNUP_DISABLED", message: L("Sign-ups are unavailable right now."))
        case "validation_failed", "email_address_invalid":
            return AppError(code: "VALIDATION_FAILED", message: L("Please check the details you entered and try again."))
        default: break
        }
        if pgCode == "23505" { return AppError(code: "UNIQUE_VIOLATION", message: L("That value is already taken.")) }
        if pgCode == "42501" { return AppError(code: "PERMISSION_DENIED", message: L("You don't have permission to do that.")) }

        switch status {
        case 401: return AppError(code: "HTTP_401", message: AppError.sessionExpired.message)
        case 403: return AppError(code: "PERMISSION_DENIED", message: L("You don't have permission to do that."))
        case 429: return .rateLimited
        case 400, 422: return AppError(code: "VALIDATION_FAILED", message: L("Please check the details you entered and try again."))
        case 500...599: return .server
        default: return .generic
        }
    }
}

private extension JSONDecoder {
    nonisolated static let snake: JSONDecoder = {
        let d = JSONDecoder(); d.keyDecodingStrategy = .convertFromSnakeCase; return d
    }()
}

private nonisolated struct EmptyBody: Encodable {}

private nonisolated struct AnyEncodable: Encodable {
    let value: any Encodable
    init(_ value: any Encodable) { self.value = value }
    func encode(to encoder: Encoder) throws { try value.encode(to: encoder) }
}

nonisolated enum ServerDate {
    static func parse(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        if let d = f.date(from: s) { return d }
        // Postgres may emit microseconds; drop the fractional part and retry.
        if let dot = s.firstIndex(of: "."), let tz = s[dot...].firstIndex(where: { $0 == "+" || $0 == "-" || $0 == "Z" }) {
            return f.date(from: String(s[..<dot]) + String(s[tz...]))
        }
        return nil
    }

    /// "yyyy-MM-dd" calendar date (relationship start, DOB).
    static func parseDay(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)
    }

    static func dayString(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
}
