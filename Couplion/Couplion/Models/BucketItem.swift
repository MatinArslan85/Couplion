import Foundation
import Observation

/// One of the two members of a Couple Space, from the current user's point of view.
enum CoupleMember: Hashable {
    case me, partner
}

struct BucketItem: Identifiable, Equatable {
    let id: UUID
    var title: String
    var note: String
    var addedBy: CoupleMember
    var isDone = false
    var completedBy: CoupleMember? = nil
    var completedAt: Date? = nil

    init(id: UUID = UUID(), title: String, note: String = "", addedBy: CoupleMember = .me) {
        self.id = id; self.title = title; self.note = note; self.addedBy = addedBy
    }
}

enum BucketFilter: String, CaseIterable, Identifiable {
    case all = "All", todo = "To do", done = "Done"
    var id: String { rawValue }
    var displayName: String {
        switch self { case .all: L("All"); case .todo: L("To do"); case .done: L("Done") }
    }
}

/// Couple-scoped bucket list backed by Supabase (`bucket_items`, RLS). Optimistic updates with rollback.
@Observable
final class BucketListStore {
    var items: [BucketItem] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    var errorMessage: String?

    @ObservationIgnored private var repo: BucketListRepository?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var myID: UUID?

    /// Binds to the session and refreshes. Call on appear and when the couple changes.
    func load(session: SessionStore) async {
        let client = session.supabase
        guard let couple = session.coupleID else {
            items = []; repo = nil; coupleID = nil; hasLoaded = false; errorMessage = nil; return
        }
        if coupleID != couple { items = []; hasLoaded = false }
        repo = BucketListRepository(client: client)
        coupleID = couple
        myID = session.userID.flatMap(UUID.init(uuidString:))
        isLoading = true
        defer { isLoading = false }
        do {
            let rows = try await repo!.fetch()
            items = rows.map(map)
            hasLoaded = true
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    private func member(_ id: UUID) -> CoupleMember { id == myID ? .me : .partner }

    private func map(_ r: ServerBucketItem) -> BucketItem {
        var item = BucketItem(id: r.id, title: r.title, note: r.note, addedBy: member(r.addedBy))
        item.isDone = r.isDone
        item.completedBy = r.isDone ? r.completedBy.map(member) ?? .partner : nil
        item.completedAt = r.isDone ? r.completedAt : nil
        return item
    }

    func add(title: String, note: String = "", by member: CoupleMember = .me) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let repo, let coupleID else { return }
        let local = BucketItem(title: t, note: note, addedBy: .me)
        items.insert(local, at: 0)
        Task {
            do {
                let row = try await repo.add(coupleID: coupleID, title: t, note: note)
                if let i = items.firstIndex(where: { $0.id == local.id }) { items[i] = map(row) }
                errorMessage = nil
            } catch {
                items.removeAll { $0.id == local.id }
                fail(error)
            }
        }
    }

    func update(_ item: BucketItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }), let repo else { return }
        let old = items[i]
        items[i].title = item.title; items[i].note = item.note
        Task {
            do {
                let row = try await repo.update(id: item.id, title: item.title, note: item.note)
                if let j = items.firstIndex(where: { $0.id == item.id }) { items[j] = map(row) }
                errorMessage = nil
            } catch {
                if let j = items.firstIndex(where: { $0.id == item.id }) { items[j] = old }
                fail(error)
            }
        }
    }

    func delete(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), let repo else { return }
        let old = items[i]
        items.remove(at: i)
        Task {
            do { try await repo.delete(id: id); errorMessage = nil }
            catch {
                items.insert(old, at: min(i, items.count))
                fail(error)
            }
        }
    }

    func toggleDone(_ id: UUID, by member: CoupleMember = .me) {
        guard let i = items.firstIndex(where: { $0.id == id }), let repo else { return }
        let old = items[i]
        items[i].isDone.toggle()
        items[i].completedBy = items[i].isDone ? .me : nil
        items[i].completedAt = items[i].isDone ? Date() : nil
        let target = items[i].isDone
        Task {
            do {
                let row = try await repo.setDone(id: id, isDone: target)
                if let j = items.firstIndex(where: { $0.id == id }) { items[j] = map(row) }
                errorMessage = nil
            } catch {
                if let j = items.firstIndex(where: { $0.id == id }) { items[j] = old }
                fail(error)
            }
        }
    }

    func contains(title: String) -> Bool {
        items.contains { $0.title.caseInsensitiveCompare(title) == .orderedSame }
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }
}
