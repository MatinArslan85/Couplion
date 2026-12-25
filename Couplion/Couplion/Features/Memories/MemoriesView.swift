import SwiftUI
import PhotosUI

struct MemoriesView: View {
    private enum Mode: String, CaseIterable {
        case timeline = "Timeline", gallery = "Gallery"
        var label: String { self == .timeline ? L("Timeline") : L("Gallery") }
    }

    @Environment(SessionStore.self) private var session
    @State private var store = MemoryStore()
    @State private var mode: Mode = .timeline
    @State private var showingAdd = false
    @State private var selected: Memory?

    init() {}
    fileprivate init(preview: [Memory]) { _store = State(initialValue: { let s = MemoryStore(); s.memories = preview; return s }()) }

    private var sorted: [Memory] { store.memories.sorted { $0.date > $1.date } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    Picker("View", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { Text(verbatim: $0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if let message = store.errorMessage {
                        CouplionCard(background: AppColor.softBlush, padding: AppSpacing.md) {
                            HStack(spacing: AppSpacing.sm) {
                                Image(systemName: "exclamationmark.triangle").foregroundStyle(AppColor.primaryContainer).accessibilityHidden(true)
                                Text(message).appText(.bodySm).frame(maxWidth: .infinity, alignment: .leading)
                                Button("Retry") { Task { await store.load(session: session) } }.appText(.labelMd).frame(minHeight: 44)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }

                    if session.coupleID == nil && store.memories.isEmpty {
                        StateMessageView(systemImage: "person.2", title: "Pair up first",
                                         message: "Your shared memories appear once you and your partner are paired.")
                            .padding(.top, AppSpacing.xl)
                    } else if store.isLoading && !store.hasLoaded {
                        ProgressView().frame(maxWidth: .infinity).padding(AppSpacing.lg).accessibilityLabel("Loading memories")
                    } else if store.memories.isEmpty {
                        StateMessageView(systemImage: "photo.on.rectangle", title: "No memories yet",
                                         message: "Add a photo and a few words. Memories you add are visible to both of you.",
                                         actionTitle: "Add a memory", action: { showingAdd = true })
                            .padding(.top, AppSpacing.xl)
                    } else if mode == .timeline {
                        ForEach(sorted) { m in
                            Button { selected = m } label: { timelineCard(m) }.buttonStyle(.plain)
                                .accessibilityHint("Opens memory")
                        }
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                            ForEach(sorted) { m in
                                Button { selected = m } label: {
                                    thumb(m).aspectRatio(1, contentMode: .fit)
                                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(m.title)
                            }
                        }
                    }
                    Text("Visible to you and your partner. Only the person who added a memory can edit or delete it. Photos only for now.")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle("Our Memories")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAdd = true } label: { Label("Add Memory", systemImage: "plus").frame(minWidth: 44, minHeight: 44) }
                        .disabled(session.coupleID == nil)
                        .accessibilityHint("Adds a photo visible to both partners")
                }
            }
            .task(id: session.coupleID) { await store.load(session: session) }
            .refreshable { await store.load(session: session) }
            .sheet(isPresented: $showingAdd) { MemoryEditor(memory: nil).environment(store) }
            .sheet(item: $selected) { m in MemoryDetailView(memoryID: m.id).environment(store) }
        }
    }

    @ViewBuilder private func thumb(_ m: Memory) -> some View {
        MemoryImage(memory: m, media: store.media)
    }

    private func addedBy(_ m: Memory) -> String {
        m.isMine ? L("Added by you") : L("Added by %@", session.partnerName ?? L("your partner"))
    }

    private func timelineCard(_ m: Memory) -> some View {
        CouplionCard(padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text(m.date, format: .dateTime.month(.wide).year()).appText(.labelMd, color: AppColor.secondary)
                thumb(m).frame(height: 180).frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityHidden(true)
                Text(m.title).appText(.headlineSm).multilineTextAlignment(.leading)
                if !m.note.isEmpty { Text(m.note).appText(.bodyMd, color: AppColor.onSurfaceVariant).multilineTextAlignment(.leading) }
                Text(verbatim: addedBy(m))
                    .appText(.labelMd, color: AppColor.warmGray)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Memory photo: local bytes (previews) or the private bucket via signed URL, with a placeholder.
struct MemoryImage: View {
    let memory: Memory
    let media: MemoryMediaService?
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let d = memory.imageData, let ui = UIImage(data: d) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                AppColor.softBlush.overlay {
                    if memory.mediaPath != nil && !failed { ProgressView() }
                    else { Image(systemName: "photo").foregroundStyle(AppColor.mutedRose) }
                }
            }
        }
        .task(id: memory.mediaPath) {
            guard let path = memory.mediaPath, let media else { return }
            do { image = try await media.image(for: path); failed = false }
            catch is CancellationError {}
            catch { failed = true }
        }
    }
}

/// Add (memory == nil) or edit (creator only) a memory.
struct MemoryEditor: View {
    let memory: Memory?
    @Environment(MemoryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var note = ""
    @State private var date = Date()
    @State private var pickerItem: PhotosPickerItem?
    @State private var photo: PreparedMedia?
    @State private var preview: UIImage?
    @State private var localError: String?

    private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    if memory == nil {
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Group {
                                if let preview {
                                    Image(uiImage: preview).resizable().scaledToFill()
                                } else {
                                    AppColor.softBlush.overlay {
                                        Label("Choose a photo (optional)", systemImage: "photo.badge.plus").appText(.labelLg, color: AppColor.secondary)
                                    }
                                }
                            }
                            .frame(height: 180).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                        }
                        .accessibilityLabel(preview == nil ? L("Choose a photo") : L("Change photo"))
                    }
                    CouplionTextField(title: "Title", placeholder: "e.g. Autumn getaway", text: $title)
                    CouplionTextField(title: "Note (optional)", placeholder: "A few words to remember it by", text: $note)
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    if let msg = localError ?? store.errorMessage {
                        Text(msg).appText(.bodySm, color: AppColor.primaryContainer)
                    }
                    CouplionButton(title: store.isSaving ? "Saving..." : (memory == nil ? "Add memory" : "Save")) { Task { await save() } }
                        .disabled(trimmed.isEmpty || trimmed.count > 120 || note.count > 4000 || store.isSaving)
                }
                .padding(AppSpacing.margin)
            }
            .background(AmbientBackground())
            .navigationTitle(memory == nil ? L("New memory") : L("Edit memory"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { photo?.deleteFiles(); dismiss() } } }
            .onAppear {
                store.errorMessage = nil
                if let memory { title = memory.title; note = memory.note; date = memory.date }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    do {
                        guard let data = try await item.loadTransferable(type: Data.self) else { throw AppError.mediaUnreadable }
                        let prepared = try MediaProcessing.prepareImage(data: data)
                        photo?.deleteFiles()
                        photo = prepared
                        preview = UIImage(contentsOfFile: prepared.thumbnailURL?.path ?? prepared.fileURL.path)
                        localError = nil
                    } catch {
                        localError = (error as? AppError)?.message ?? AppError.mediaUnreadable.message
                    }
                    pickerItem = nil
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() async {
        localError = nil
        let ok: Bool
        if let memory {
            ok = await store.update(memory, title: trimmed, note: note, date: date)
        } else {
            let p = photo; photo = nil
            ok = await store.add(title: trimmed, note: note, date: date, photo: p)
        }
        if ok { dismiss() }
    }
}

/// Full memory; edit/delete only for the creator.
struct MemoryDetailView: View {
    let memoryID: UUID
    @Environment(MemoryStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmDelete = false

    private var memory: Memory? { store.memories.first { $0.id == memoryID } }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let m = memory {
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        MemoryImage(memory: m, media: store.media)
                            .frame(minHeight: 240, maxHeight: 360).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            .accessibilityLabel(m.title)
                        Text(m.date, style: .date).appText(.labelMd, color: AppColor.secondary)
                        Text(m.title).appText(.headlineMd)
                        if !m.note.isEmpty { Text(m.note).appText(.bodyMd, color: AppColor.onSurfaceVariant) }
                        Text(verbatim: m.isMine ? L("Added by you") : L("Added by %@", session.partnerName ?? L("your partner")))
                            .appText(.labelMd, color: AppColor.warmGray)
                        if m.isMine {
                            CouplionButton(title: "Edit", variant: .secondary, systemImage: "pencil") { editing = true }
                            if confirmDelete {
                                CouplionButton(title: "Delete for both of you", variant: .secondary) {
                                    Task { await store.delete(m); dismiss() }
                                }
                            } else {
                                CouplionButton(title: "Delete", variant: .ghost) { confirmDelete = true }
                            }
                        } else {
                            Text("Only the person who added this memory can edit or delete it.")
                                .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        }
                    }
                    .padding(AppSpacing.margin)
                }
            }
            .background(AmbientBackground())
            .navigationTitle("Memory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .sheet(isPresented: $editing) { if let m = memory { MemoryEditor(memory: m).environment(store) } }
            .onChange(of: memory == nil) { _, gone in if gone { dismiss() } }
        }
    }
}

#Preview("Empty") { MemoriesView().environment(SessionStore()) }
#Preview("Demo") {
    MemoriesView(preview: [
        Memory(title: "Autumn getaway", note: "Three days without signal.", date: .now),
        Memory(title: "Anniversary dinner", date: .now.addingTimeInterval(-86400 * 90))
    ])
    .environment(SessionStore())
}
