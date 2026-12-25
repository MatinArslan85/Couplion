import Foundation

/// Public client configuration.
///
/// SECURITY: only the *publishable* (anon-equivalent) key belongs in the client.
/// Service-role / secret keys, signing keys and any privileged credential must NEVER
/// be added to this app, to Info.plist or to Git. Authorization is enforced by RLS and
/// SECURITY DEFINER RPCs on the server.
enum AppConfig {
    static let supabaseURL = URL(string: "https://mzfzlulzutxwzlhgohbq.supabase.co")!
    static let supabasePublishableKey = "sb_publishable_3Kby7q6YDMdnjQSVqGF4fA_YvKbw1A7"
    static let requestTimeout: TimeInterval = 15
}
