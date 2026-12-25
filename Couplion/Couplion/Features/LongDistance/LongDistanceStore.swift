import Foundation
import Observation

struct WatchPlan: Identifiable, Equatable {
    let id: UUID
    var title: String
    var date: Date
}

/// Couple-shared long-distance data: partner time zone, next meeting, watch plans (Supabase, RLS).
@Observable
final class LongDistanceStore {
    private(set) var plans: [WatchPlan] = []
    private(set) var nextMeetingAt: Date?
    private(set) var nextMeetingLabel: String?
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    var errorMessage: String?

    @ObservationIgnored private var repo: LongDistanceRepository?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var partnerID: UUID?

    func load(session: SessionStore) async {
        guard let couple = session.coupleID, case .active(_, let partner, _) = session.pairingStatus else {
            plans = []; nextMeetingAt = nil; nextMeetingLabel = nil; repo = nil; coupleID = nil
            hasLoaded = false; errorMessage = nil; return
        }
        if coupleID != couple { plans = []; nextMeetingAt = nil; nextMeetingLabel = nil; hasLoaded = false }
        let repo = LongDistanceRepository(client: session.supabase)
        self.repo = repo; coupleID = couple; partnerID = partner.id
        isLoading = true
        defer { isLoading = false }
        do {
            async let zones = repo.fetchZones()
            async let settings = repo.fetchSettings()
            async let rows = repo.fetchPlans()
            let (z, s, p) = try await (zones, settings, rows)
            if let tz = z.first(where: { $0.userId == partner.id })?.timezone { session.partnerTimeZoneID = tz }
            nextMeetingAt = s?.nextMeetingAt
            nextMeetingLabel = s?.nextMeetingLabel
            plans = p.map { WatchPlan(id: $0.id, title: $0.title, date: $0.startsAt) }
            hasLoaded = true
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    /// Stores the partner's zone (chosen by this user) for the couple. Rolls back the session value on failure.
    func setPartnerZone(_ id: String, session: SessionStore) {
        guard let repo, let coupleID, let partnerID else { session.partnerTimeZoneID = id; return }
        let old = session.partnerTimeZoneID
        session.partnerTimeZoneID = id
        Task {
            do { try await repo.setZone(coupleID: coupleID, userID: partnerID, timezone: id); errorMessage = nil }
            catch { session.partnerTimeZoneID = old; fail(error) }
        }
    }

    func setNextMeeting(date: Date?, label: String?) {
        guard let repo, let coupleID else { return }
        let (oldAt, oldLabel) = (nextMeetingAt, nextMeetingLabel)
        let clean = label?.trimmingCharacters(in: .whitespacesAndNewlines)
        let l = (clean?.isEmpty ?? true) ? nil : String(clean!.prefix(120))
        nextMeetingAt = date; nextMeetingLabel = date == nil ? nil : l
        let sent = nextMeetingLabel
        Task {
            do { try await repo.saveSettings(coupleID: coupleID, nextMeetingAt: date, label: sent); errorMessage = nil }
            catch { nextMeetingAt = oldAt; nextMeetingLabel = oldLabel; fail(error) }
        }
    }

    func addPlan(title: String, date: Date) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let repo, let coupleID else { return }
        let local = WatchPlan(id: UUID(), title: t, date: date)
        plans.append(local); plans.sort { $0.date < $1.date }
        Task {
            do {
                let row = try await repo.addPlan(coupleID: coupleID, title: t, startsAt: date)
                if let i = plans.firstIndex(where: { $0.id == local.id }) {
                    plans[i] = WatchPlan(id: row.id, title: row.title, date: row.startsAt)
                    plans.sort { $0.date < $1.date }
                }
                errorMessage = nil
            } catch {
                plans.removeAll { $0.id == local.id }
                fail(error)
            }
        }
    }

    func deletePlan(_ id: UUID) {
        guard let i = plans.firstIndex(where: { $0.id == id }), let repo else { return }
        let old = plans[i]
        plans.remove(at: i)
        Task {
            do { try await repo.deletePlan(id: id); errorMessage = nil }
            catch {
                plans.append(old); plans.sort { $0.date < $1.date }
                fail(error)
            }
        }
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }
}
