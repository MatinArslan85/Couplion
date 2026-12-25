import Foundation
import Observation

enum WishCategory: String, CaseIterable, Identifiable, Codable {
    case fashion, tech, home, experiences, books, beauty, travel, food, other
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .fashion: L("Fashion")
        case .tech: L("Tech")
        case .home: L("Home")
        case .experiences: L("Experiences")
        case .books: L("Books")
        case .beauty: L("Beauty")
        case .travel: L("Travel")
        case .food: L("Food")
        case .other: L("Other")
        }
    }
    var symbol: String {
        switch self {
        case .fashion: "tshirt"
        case .tech: "laptopcomputer"
        case .home: "house"
        case .experiences: "ticket"
        case .books: "book"
        case .beauty: "sparkles"
        case .travel: "airplane"
        case .food: "fork.knife"
        case .other: "gift"
        }
    }
}

enum WishPriority: Int, CaseIterable, Identifiable, Codable {
    case low, medium, high
    var id: Int { rawValue }
    var displayName: String {
        switch self { case .low: L("Low"); case .medium: L("Medium"); case .high: L("High") }
    }
    var symbol: String {
        switch self { case .low: "arrow.down"; case .medium: "equal"; case .high: "arrow.up" }
    }
}

/// Ownership from the current user's point of view.
enum WishOwner: Hashable, Codable {
    case me, partner, shared
}

struct WishItem: Identifiable, Equatable {
    let id: UUID
    var title: String
    var category: WishCategory
    var price: Decimal?
    var currencyCode: String
    var url: URL?
    var note: String
    var priority: WishPriority
    var owner: WishOwner
    var isGot: Bool
    var imageData: Data?
    let createdAt: Date
    let createdBy: CoupleMember

    init(id: UUID = UUID(), title: String, category: WishCategory = .other, price: Decimal? = nil,
         currencyCode: String = Money.defaultCurrencyCode, url: URL? = nil, note: String = "",
         priority: WishPriority = .medium, owner: WishOwner = .me, isGot: Bool = false,
         imageData: Data? = nil, createdAt: Date = Date(), createdBy: CoupleMember = .me) {
        self.id = id; self.title = title; self.category = category; self.price = price
        self.currencyCode = currencyCode; self.url = url; self.note = note; self.priority = priority
        self.owner = owner; self.isGot = isGot; self.imageData = imageData
        self.createdAt = createdAt; self.createdBy = createdBy
    }

    /// Items the current user may edit/delete: own and shared. Partner-owned are read-only.
    var isEditableByMe: Bool { owner != .partner }
}

// MARK: - Pure validation helpers (unit-testable)

enum WishValidation {
    static func isValidTitle(_ title: String) -> Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Returns a URL only for http/https with a non-empty host. Rejects javascript:, file:, data:, etc.
    static func validatedURL(_ text: String) -> URL? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(where: \.isWhitespace),
              let comps = URLComponents(string: t),
              let scheme = comps.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = comps.host, !host.isEmpty,
              let url = comps.url else { return nil }
        return url
    }

    /// Empty text is valid (link is optional); non-empty must be a valid http/https URL.
    static func isValidOptionalURL(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || validatedURL(text) != nil
    }

    /// Empty price is valid (optional); otherwise must parse to a non-negative Decimal.
    static func isValidOptionalPrice(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return true }
        guard let d = Money.parse(t) else { return false }
        return d >= 0
    }
}

/// Server-backed store (Supabase, RLS-enforced). Partner-owned wishes are read-only for me.
/// With no repository configured (previews/demo) it behaves as a purely local store.
@Observable
final class WishlistStore {
    var items: [WishItem] = []
    var isLoading = false
    var errorMessage: String?
    private(set) var hasLoaded = false

    @ObservationIgnored private var repository: WishlistRepository?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var myID: UUID?
    @ObservationIgnored private var loadToken = UUID()

    func items(for owner: WishOwner, category: WishCategory?) -> [WishItem] {
        items.filter { $0.owner == owner && (category == nil || $0.category == category) }
    }

    /// Loads the couple's wishes. Call when the view appears and when the couple changes.
    func load(session: SessionStore) async {
        repository = WishlistRepository(client: session.supabase)
        myID = session.userID.flatMap(UUID.init(uuidString:))
        guard let cid = session.coupleID else {
            coupleID = nil; items = []; hasLoaded = false; errorMessage = nil; isLoading = false
            return
        }
        if coupleID != cid { items = []; hasLoaded = false }
        coupleID = cid
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            let rows = try await repository!.fetchAll(coupleID: cid)
            guard loadToken == token else { return }
            let images = Dictionary(items.compactMap { i in i.imageData.map { (i.id, $0) } }, uniquingKeysWith: { a, _ in a })
            items = rows.map { map($0, imageData: images[$0.id]) }
            errorMessage = nil
            hasLoaded = true
        } catch is CancellationError {
        } catch {
            guard loadToken == token else { return }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    private func map(_ r: ServerWish, imageData: Data?) -> WishItem {
        let owner: WishOwner = r.ownerUserId == nil ? .shared : (r.ownerUserId == myID ? .me : .partner)
        return WishItem(id: r.id, title: r.title, category: WishCategory(rawValue: r.category) ?? .other,
                        price: r.price, currencyCode: r.currencyCode, url: r.url.flatMap(URL.init(string:)),
                        note: r.note, priority: WishPriority(rawValue: r.priority) ?? .medium, owner: owner,
                        isGot: r.isGot, imageData: imageData, createdAt: r.createdAt,
                        createdBy: r.createdBy == myID ? .me : .partner)
    }

    func add(_ item: WishItem) {
        guard WishValidation.isValidTitle(item.title), item.owner != .partner else { return }
        items.insert(item, at: 0)
        guard let repo = repository, let cid = coupleID else { return }
        let owner: UUID? = item.owner == .me ? myID : nil
        Task {
            do {
                let row = try await repo.insert(item, coupleID: cid, ownerUserID: owner)
                if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = map(row, imageData: item.imageData) }
                errorMessage = nil
            } catch {
                items.removeAll { $0.id == item.id }
                fail(error)
            }
        }
    }

    func update(_ item: WishItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }), items[i].isEditableByMe else { return }
        let previous = items[i]
        items[i] = item
        persist(item, rollbackTo: previous)
    }

    func delete(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].isEditableByMe else { return }
        let removed = items.remove(at: i)
        guard let repo = repository else { return }
        Task {
            do { try await repo.delete(id: id); errorMessage = nil }
            catch {
                if !items.contains(where: { $0.id == id }) { items.insert(removed, at: min(i, items.count)) }
                fail(error)
            }
        }
    }

    func toggleGot(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].isEditableByMe else { return }
        let previous = items[i]
        items[i].isGot.toggle()
        persist(items[i], rollbackTo: previous)
    }

    private func persist(_ item: WishItem, rollbackTo previous: WishItem) {
        guard let repo = repository else { return }
        Task {
            do {
                let row = try await repo.update(item)
                if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = map(row, imageData: items[i].imageData) }
                errorMessage = nil
            } catch {
                if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = previous }
                fail(error)
            }
        }
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }

    static var demo: WishlistStore {
        let s = WishlistStore()
        s.items = [
            WishItem(title: "Linen shirt", category: .fashion, price: 45, url: URL(string: "https://example.com/shirt"), priority: .high, owner: .me),
            WishItem(title: "Weekend in Lisbon", category: .travel, priority: .medium, owner: .shared, createdBy: .partner),
            WishItem(title: "Paperback novel", category: .books, price: 12, priority: .low, owner: .partner, createdBy: .partner)
        ]
        return s
    }
}
