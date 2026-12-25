import Foundation

/// User-safe error. `message` is always calm, non-technical copy written by us.
/// Raw server text, SQL errors, tokens and request bodies are never stored here.
nonisolated struct AppError: Error, LocalizedError, Equatable {
    /// Stable machine code, e.g. "OFFLINE", "INVALID_CREDENTIALS", "INVITE_EXPIRED".
    let code: String
    let message: String

    var errorDescription: String? { message }

    static var offline: AppError { AppError(code: "OFFLINE", message: L("You appear to be offline. Check your connection and try again.")) }
    static var timeout: AppError { AppError(code: "TIMEOUT", message: L("That took too long. Please try again.")) }
    static var generic: AppError { AppError(code: "UNKNOWN", message: L("Something went wrong. Please try again.")) }
    static var server: AppError { AppError(code: "SERVER_ERROR", message: L("We couldn't reach our servers just now. Please try again in a moment.")) }
    static var decoding: AppError { AppError(code: "BAD_RESPONSE", message: L("We got an unexpected response. Please try again.")) }
    static var sessionExpired: AppError { AppError(code: "SESSION_EXPIRED", message: L("Your session has ended. Please log in again.")) }
    static var rateLimited: AppError { AppError(code: "RATE_LIMITED", message: L("Too many attempts. Please wait a little while and try again.")) }
    static var unauthorized: AppError { AppError(code: "AUTH_REQUIRED", message: L("Please log in to continue.")) }
}
