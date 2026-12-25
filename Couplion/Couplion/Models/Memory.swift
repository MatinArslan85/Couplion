import Foundation

/// Shared memory (photos only; video scope is an OPEN decision, PD-02). Backed by `memories` + `memory_media`.
/// The partner can read every memory; only the creator (`isMine`) can edit or delete it.
struct Memory: Identifiable, Equatable {
    let id: UUID
    var title: String
    var note: String
    var date: Date
    /// Object path in the private `memory-media` bucket (`<couple_id>/<uuid>.jpg`), nil when the memory has no photo.
    var mediaPath: String?
    var createdBy: UUID?
    var isMine: Bool
    /// Local-only image bytes (previews).
    var imageData: Data?

    init(id: UUID = UUID(), title: String, note: String = "", date: Date = .now, imageData: Data? = nil,
         mediaPath: String? = nil, createdBy: UUID? = nil, isMine: Bool = true) {
        self.id = id; self.title = title; self.note = note; self.date = date; self.imageData = imageData
        self.mediaPath = mediaPath; self.createdBy = createdBy; self.isMine = isMine
    }
}
