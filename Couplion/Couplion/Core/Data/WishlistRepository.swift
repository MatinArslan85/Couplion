import Foundation

/// A wish row as stored on the server. `ownerUserId == nil` means a shared wish.
nonisolated struct ServerWish: Decodable, Equatable {
    let id: UUID
    let coupleId: UUID
    let ownerUserId: UUID?
    let title: String
    let category: String
    let price: Decimal?
    let currencyCode: String
    let url: String?
    let note: String
    let priority: Int
    let isGot: Bool
    let createdBy: UUID
    let createdAt: Date
}

/// Couple-scoped wishlist access. Authorization is enforced by RLS; the UI mirrors it.
final class WishlistRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,couple_id,owner_user_id,title,category,price,currency_code,url,note,priority,is_got,created_by,created_at"
    private static let returnRep = ["Prefer": "return=representation"]

    private struct Insert: Encodable {
        let id: UUID
        let coupleId: UUID
        let ownerUserId: UUID?
        let title: String
        let category: String
        let price: Decimal?
        let currencyCode: String
        let url: String?
        let note: String
        let priority: Int
        let isGot: Bool

        // Explicit so absent optionals are omitted (server defaults apply: null owner = shared).
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(id, forKey: .id); try c.encode(coupleId, forKey: .coupleId)
            try c.encodeIfPresent(ownerUserId, forKey: .ownerUserId)
            try c.encode(title, forKey: .title); try c.encode(category, forKey: .category)
            try c.encodeIfPresent(price, forKey: .price)
            try c.encode(currencyCode, forKey: .currencyCode)
            try c.encodeIfPresent(url, forKey: .url)
            try c.encode(note, forKey: .note); try c.encode(priority, forKey: .priority)
            try c.encode(isGot, forKey: .isGot)
        }
        enum CodingKeys: String, CodingKey { case id, coupleId, ownerUserId, title, category, price, currencyCode, url, note, priority, isGot }
    }

    /// Full edit. Nulls are sent explicitly so clearing price/link works. Owner is immutable and never sent.
    private struct Patch: Encodable {
        let title: String
        let category: String
        let price: Decimal?
        let currencyCode: String
        let url: String?
        let note: String
        let priority: Int
        let isGot: Bool

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(title, forKey: .title); try c.encode(category, forKey: .category)
            if let price { try c.encode(price, forKey: .price) } else { try c.encodeNil(forKey: .price) }
            try c.encode(currencyCode, forKey: .currencyCode)
            if let url { try c.encode(url, forKey: .url) } else { try c.encodeNil(forKey: .url) }
            try c.encode(note, forKey: .note); try c.encode(priority, forKey: .priority)
            try c.encode(isGot, forKey: .isGot)
        }
        enum CodingKeys: String, CodingKey { case title, category, price, currencyCode, url, note, priority, isGot }
    }

    private struct DeleteParams: Encodable { let pKind: String; let pId: UUID }
    private struct DeleteResult: Decodable { let ok: Bool; let code: String? }

    func fetchAll(coupleID: UUID) async throws -> [ServerWish] {
        try await client.send("GET", "/rest/v1/wish_items",
                              query: [.init(name: "select", value: Self.columns),
                                      .init(name: "couple_id", value: "eq.\(coupleID.uuidString)"),
                                      .init(name: "deleted_at", value: "is.null"),
                                      .init(name: "order", value: "created_at.desc")],
                              as: [ServerWish].self)
    }

    func insert(_ item: WishItem, coupleID: UUID, ownerUserID: UUID?) async throws -> ServerWish {
        let body = Insert(id: item.id, coupleId: coupleID, ownerUserId: ownerUserID, title: item.title,
                          category: item.category.rawValue, price: item.price, currencyCode: item.currencyCode,
                          url: item.url?.absoluteString, note: item.note, priority: item.priority.rawValue, isGot: item.isGot)
        let rows = try await client.send("POST", "/rest/v1/wish_items", query: [.init(name: "select", value: Self.columns)],
                                         body: body, headers: Self.returnRep, as: [ServerWish].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    func update(_ item: WishItem) async throws -> ServerWish {
        let body = Patch(title: item.title, category: item.category.rawValue, price: item.price,
                         currencyCode: item.currencyCode, url: item.url?.absoluteString, note: item.note,
                         priority: item.priority.rawValue, isGot: item.isGot)
        let rows = try await client.send("PATCH", "/rest/v1/wish_items",
                                         query: [.init(name: "id", value: "eq.\(item.id.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "select", value: Self.columns)],
                                         body: body, headers: Self.returnRep, as: [ServerWish].self)
        // RLS hides rows the caller cannot update: an empty result means no permission or already deleted.
        guard let row = rows.first else { throw AppError(code: "PERMISSION_DENIED", message: L("You can't change this wish. It may have been removed.")) }
        return row
    }

    func delete(id: UUID) async throws {
        let r = try await client.rpc("delete_shared_item", params: DeleteParams(pKind: "wish", pId: id), as: DeleteResult.self)
        if r.ok { return }
        switch r.code {
        case "NOT_FOUND": return // already gone
        case "FORBIDDEN": throw AppError(code: "PERMISSION_DENIED", message: L("Only your partner can delete their wishes."))
        case "AUTH_REQUIRED": throw AppError.unauthorized
        default: throw AppError.generic
        }
    }
}
