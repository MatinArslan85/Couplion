import Foundation
import Observation
import PhotosUI

/// Couple-scoped memories backed by Supabase (`memories`, `memory_media`, private `memory-media` bucket).
@Observable
final class MemoryStore {
    var memories: [Memory] = []
    private(set) var isLoading = false
    private(set) var isSaving = false
    private(set) var hasLoaded = false
    var errorMessage: String?

    @ObservationIgnored private var repo: MemoryRepository?
    @ObservationIgnored private(set) var media: MemoryMediaService?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var myID: UUID?

    func load(session: SessionStore) async {
        guard let couple = session.coupleID else {
            memories = []; repo = nil; media = nil; coupleID = nil; hasLoaded = false; errorMessage = nil; return
        }
        if coupleID != couple { memories = []; hasLoaded = false; media = MemoryMediaService(client: session.supabase) }
        if media == nil { media = MemoryMediaService(client: session.supabase) }
        repo = MemoryRepository(client: session.supabase)
        coupleID = couple
        myID = session.userID.flatMap(UUID.init(uuidString:))
        isLoading = true
        defer { isLoading = false }
        do {
            memories = try await repo!.fetch().map(map)
            hasLoaded = true
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    private func map(_ s: ServerMemory) -> Memory {
        let path = s.memoryMedia?.sorted { $0.position < $1.position }.first?.mediaPath
        return Memory(id: s.id, title: s.title, note: s.note, date: ServerDate.parseDay(s.memoryDate) ?? s.createdAt,
                      mediaPath: path, createdBy: s.createdBy, isMine: s.createdBy == myID)
    }

    /// Uploads the photo (if any), creates the memory, then links the photo. Returns true on success.
    func add(title: String, note: String, date: Date, photo: PreparedMedia?) async -> Bool {
        guard let repo, let media, let couple = coupleID else { errorMessage = AppError.unauthorized.message; return false }
        isSaving = true
        defer { isSaving = false }
        defer { photo?.deleteFiles() }
        var path: String?
        do {
            if let photo {
                let p = MemoryMediaService.objectPath(coupleID: couple, id: UUID())
                try await media.upload(fileURL: photo.fileURL, path: p, mime: photo.mime)
                path = p
            }
            let row: ServerMemory
            do { row = try await repo.add(coupleID: couple, title: title, note: note, date: date) }
            catch { if let path { await media.discard(path: path) }; throw error }
            if let photo, let path {
                do {
                    try await repo.attachMedia(memoryID: row.id, coupleID: couple, path: path, mime: photo.mime,
                                               size: photo.size, width: photo.width, height: photo.height)
                } catch {
                    try? await repo.delete(id: row.id)
                    await media.discard(path: path)
                    throw error
                }
            }
            var m = map(row); m.mediaPath = path
            memories.append(m)
            errorMessage = nil
            return true
        } catch {
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
            return false
        }
    }

    func update(_ memory: Memory, title: String, note: String, date: Date) async -> Bool {
        guard let repo, memory.isMine, let i = memories.firstIndex(where: { $0.id == memory.id }) else { return false }
        let old = memories[i]
        memories[i].title = title; memories[i].note = note; memories[i].date = date
        do { try await repo.update(id: memory.id, title: title, note: note, date: date); errorMessage = nil; return true }
        catch {
            if let j = memories.firstIndex(where: { $0.id == memory.id }) { memories[j] = old }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
            return false
        }
    }

    func delete(_ memory: Memory) async {
        guard let repo, memory.isMine, let i = memories.firstIndex(where: { $0.id == memory.id }) else { return }
        let old = memories[i]
        memories.remove(at: i)
        do { try await repo.delete(id: memory.id); errorMessage = nil }
        catch {
            memories.append(old)
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }
}
