import Foundation

enum RealtimeConnectionState: Equatable, Sendable { case connecting, connected, reconnecting, offline }

enum ChatEvent: Sendable {
    case inserted(ServerMessage)
    case connectionState(RealtimeConnectionState)
}

/// Supabase Realtime (Phoenix protocol vsn 1.0.0, JSON) over URLSessionWebSocketTask.
/// Subscribes to INSERTs on public.messages for one couple; RLS still applies server-side.
/// Never logs tokens or message bodies.
final class RealtimeClient {
    let events: AsyncStream<ChatEvent>
    private let continuation: AsyncStream<ChatEvent>.Continuation
    private weak var tokenSource: AccessTokenSource?
    private var runTask: Task<Void, Never>?
    private static let heartbeatInterval: Duration = .seconds(25)

    init(tokenSource: AccessTokenSource) {
        self.tokenSource = tokenSource
        let (stream, cont) = AsyncStream.makeStream(of: ChatEvent.self)
        events = stream; continuation = cont
    }

    /// Starts (or restarts) the subscription for this couple. Safe to call repeatedly.
    func start(coupleID: UUID) {
        runTask?.cancel()
        emit(.connecting)
        runTask = Task { [weak self] in await self?.runLoop(coupleID: coupleID) }
    }

    /// Stops and closes the socket (sign-out, unpair, background).
    func stop() {
        runTask?.cancel(); runTask = nil
        emit(.offline)
    }

    private func emit(_ s: RealtimeConnectionState) { continuation.yield(.connectionState(s)) }

    // MARK: Reconnect loop

    private func runLoop(coupleID: UUID) async {
        var attempt = 0
        while !Task.isCancelled {
            let outcome = await connectOnce(coupleID: coupleID)
            if Task.isCancelled { return }
            switch outcome {
            case .signedOut:
                emit(.offline); return
            case .joined:
                attempt = 0
            case .failed:
                attempt += 1
            }
            emit(attempt >= 3 ? .offline : .reconnecting)
            let base = min(30.0, pow(2.0, Double(min(attempt, 5))))
            let delay = base * Double.random(in: 0.8...1.2)
            try? await Task.sleep(for: .seconds(min(delay, 30)))
            if !Task.isCancelled { emit(.reconnecting) }
        }
    }

    private enum Outcome { case signedOut, joined, failed }

    private func connectOnce(coupleID: UUID) async -> Outcome {
        guard let token = await tokenSource?.currentAccessToken() else { return .signedOut }
        guard var comps = URLComponents(url: AppConfig.supabaseURL, resolvingAgainstBaseURL: false) else { return .failed }
        comps.scheme = "wss"
        comps.path = "/realtime/v1/websocket"
        comps.queryItems = [.init(name: "apikey", value: AppConfig.supabasePublishableKey), .init(name: "vsn", value: "1.0.0")]
        guard let url = comps.url else { return .failed }

        let topic = "realtime:chat-\(coupleID.uuidString.lowercased())"
        let socket = URLSession.shared.webSocketTask(with: url)
        socket.resume()
        var ref = 0
        func nextRef() -> String { ref += 1; return String(ref) }
        let joinRef = nextRef()
        var joined = false
        var sentToken = token
        var pendingHeartbeat: String?

        func send(_ topic: String, _ event: String, _ payload: [String: Any], _ ref: String) async -> Bool {
            let obj: [String: Any] = ["topic": topic, "event": event, "payload": payload, "ref": ref]
            guard let data = try? JSONSerialization.data(withJSONObject: obj), let text = String(data: data, encoding: .utf8) else { return false }
            do { try await socket.send(.string(text)); return true } catch { return false }
        }

        let join: [String: Any] = [
            "config": ["postgres_changes": [["event": "INSERT", "schema": "public", "table": "messages",
                                             "filter": "couple_id=eq.\(coupleID.uuidString.lowercased())"]]],
            "access_token": token
        ]
        guard await send(topic, "phx_join", join, joinRef) else { socket.cancel(with: .goingAway, reason: nil); return .failed }

        // Heartbeat + token refresh watcher.
        let heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.heartbeatInterval)
                if Task.isCancelled { return }
                if pendingHeartbeat != nil { socket.cancel(with: .goingAway, reason: nil); return }   // no reply: half-open socket
                let hb = nextRef(); pendingHeartbeat = hb
                if await !send("phoenix", "heartbeat", [:], hb) { socket.cancel(with: .goingAway, reason: nil); return }
                guard let self else { return }
                if let fresh = await self.tokenSource?.currentAccessToken() {
                    if fresh != sentToken, joined {
                        sentToken = fresh
                        _ = await send(topic, "access_token", ["access_token": fresh], nextRef())
                    }
                } else {
                    socket.cancel(with: .normalClosure, reason: nil); return   // signed out
                }
            }
        }
        defer { heartbeat.cancel(); socket.cancel(with: .goingAway, reason: nil) }

        return await withTaskCancellationHandler {
            while !Task.isCancelled {
                let message: URLSessionWebSocketTask.Message
                do { message = try await socket.receive() } catch { break }
                guard case .string(let text) = message,
                      let obj = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
                      let event = obj["event"] as? String else { continue }
                let payload = obj["payload"] as? [String: Any] ?? [:]
                let msgRef = obj["ref"] as? String
                switch event {
                case "phx_reply":
                    if msgRef == joinRef {
                        // `.connected` waits for the server's "Subscribed to PostgreSQL" system event:
                        // the join reply arrives slightly before change delivery is active.
                        if (payload["status"] as? String) == "ok" { joined = true }
                        else { return .failed }
                    } else if msgRef == pendingHeartbeat { pendingHeartbeat = nil }
                case "system":
                    if (payload["extension"] as? String) == "postgres_changes",
                       (payload["status"] as? String) == "ok" { emit(.connected) }
                    else if (payload["status"] as? String) == "error" { return .failed }
                case "postgres_changes":
                    guard let data = payload["data"] as? [String: Any],
                          (data["type"] as? String) == "INSERT",
                          let record = data["record"] as? [String: Any],
                          let m = ServerMessage(json: record), m.coupleID == coupleID else { continue }
                    continuation.yield(.inserted(m))
                case "phx_close", "phx_error":
                    return joined ? .joined : .failed
                default: break
                }
            }
            if Task.isCancelled { return .failed }
            return tokenSource == nil ? .signedOut : (joined ? .joined : .failed)
        } onCancel: {
            socket.cancel(with: .goingAway, reason: nil)
        }
    }
}
