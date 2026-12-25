import SwiftUI

/// Love Notes: write to your partner now or for a chosen date. Recipients see a sealed card until it unlocks.
struct LoveNotesView: View {
    @Environment(LoveNoteStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.locale) private var locale
    @State private var showingWrite = false
    @State private var editing: LoveNote?
    @State private var pendingDelete: LoveNote?

    private let viewer: CoupleMember = .me
    private var partner: String { session.partnerName ?? L("Your partner") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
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
                if session.coupleID == nil {
                    StateMessageView(systemImage: "person.2", title: "Pair up first",
                                     message: "Love notes appear once you and your partner are paired.")
                } else if store.isLoading && !store.hasLoaded {
                    ProgressView().frame(maxWidth: .infinity).padding(AppSpacing.lg).accessibilityLabel("Loading notes")
                } else if store.notes.isEmpty {
                    StateMessageView(systemImage: "envelope", title: "No notes yet",
                                     message: "Write something kind for \(partner). Send it now or keep it sealed until a special day.",
                                     actionTitle: "Write a note") { showingWrite = true }
                } else {
                    ForEach(store.notes) { row($0) }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Love notes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingWrite = true } label: { Image(systemName: "square.and.pencil").frame(width: 44, height: 44) }
                    .accessibilityLabel("Write a note")
            }
        }
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .sheet(isPresented: $showingWrite) { LoveNoteEditor(note: nil) }
        .sheet(item: $editing) { LoveNoteEditor(note: $0) }
        .confirmationDialog("Delete this note?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
            Button("Delete note", role: .destructive) {
                if let n = pendingDelete { store.delete(n.id, by: viewer) }
                pendingDelete = nil
            }
            Button("Keep it", role: .cancel) { pendingDelete = nil }
        }
    }

    private func authorName(_ n: LoveNote) -> String { n.author == .me ? L("You") : partner }

    @ViewBuilder
    private func row(_ note: LoveNote) -> some View {
        let unlocked = note.isUnlocked()
        CouplionCard(background: unlocked ? AppColor.surfaceLowest : AppColor.surfaceLow, padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: unlocked ? "envelope.open" : "lock.fill").foregroundStyle(AppColor.secondary).accessibilityHidden(true)
                    Text(note.title).appText(.labelLg)
                    Spacer(minLength: 0)
                }
                Text("From \(authorName(note))").appText(.labelMd, color: AppColor.warmGray)
                if let body = note.visibleBody(for: viewer) {
                    Text(body).appText(.bodyMd)
                }
                if !unlocked, let at = note.unlockAt {
                    Label(note.author == viewer ? L("Unlocks %@ for %@", at.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale)), partner) : L("Sealed. Opens %@", CountdownText.until(at)),
                          systemImage: "hourglass").appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                if note.canModify(by: viewer) {
                    HStack(spacing: AppSpacing.sm) {
                        CouplionButton(title: "Edit", variant: .secondary, systemImage: "pencil", height: 44) { editing = note }
                        CouplionButton(title: "Delete", variant: .ghost, systemImage: "trash", height: 44) { pendingDelete = note }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct LoveNoteEditor: View {
    @Environment(LoveNoteStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let note: LoveNote?
    @State private var title = ""
    @State private var text = ""
    @State private var scheduled = false
    @State private var unlockAt = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "Title", placeholder: "A few words", text: $title)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Note").appText(.labelMd, color: AppColor.onSurfaceVariant)
                        TextEditor(text: $text)
                            .appText(.bodyMd, color: AppColor.charcoal)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 140)
                            .padding(10)
                            .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous).stroke(AppColor.inputBorder, lineWidth: 1))
                            .accessibilityLabel("Note text")
                    }
                    CouplionCard(padding: AppSpacing.md) {
                        VStack(alignment: .leading, spacing: AppSpacing.xs) {
                            Toggle("Unlock on a date", isOn: $scheduled).appText(.labelLg).frame(minHeight: 44)
                            if scheduled {
                                DatePicker("Unlock on", selection: $unlockAt, in: Date.now..., displayedComponents: .date)
                                    .appText(.bodyMd).frame(minHeight: 44)
                            }
                            Text(scheduled ? L("Your partner sees a sealed note with a countdown. They can’t read it until that day. You can edit or delete it until then.")
                                           : L("Your partner can read this as soon as you send it."))
                                .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle(note == nil ? L("New note") : L("Edit note"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.frame(minHeight: 44) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(scheduled ? L("Seal") : L("Send")) { save() }.disabled(!canSave).frame(minHeight: 44)
                }
            }
            .onAppear {
                guard let note else { return }
                title = note.title; text = note.visibleBody(for: .me) ?? ""
                if let at = note.unlockAt { scheduled = true; unlockAt = at }
            }
        }
    }

    private func save() {
        // The server rejects unlock times in the past, so "today" means "now".
        let date: Date? = scheduled ? max(Calendar.current.startOfDay(for: unlockAt), .now) : nil
        if let note { store.update(note.id, title: title, body: text, unlockAt: date) }
        else { store.add(title: title, body: text, unlockAt: date) }
        dismiss()
    }
}

#Preview("Notes") {
    NavigationStack { LoveNotesView() }
        .environment(LoveNoteStore(notes: [
            LoveNote(title: "For your birthday", body: "Happy birthday, my love.", author: .partner, unlockAt: Calendar.current.date(byAdding: .day, value: 20, to: .now)),
            LoveNote(title: "Open when you’re tired", body: "You’re doing great.", author: .me, unlockAt: Calendar.current.date(byAdding: .day, value: 5, to: .now)),
            LoveNote(title: "Thinking of you", body: "Just because.", author: .partner)]))
        .environment(SessionStore())
}
#Preview("Empty") { NavigationStack { LoveNotesView() }.environment(LoveNoteStore()).environment(SessionStore()) }
#Preview("Editor") { LoveNoteEditor(note: nil).environment(LoveNoteStore()) }
