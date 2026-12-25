import SwiftUI
import PhotosUI

/// Time Capsule list. Contents stay hidden (count only) until the open date.
struct TimeCapsuleListView: View {
    @Environment(TimeCapsuleStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.locale) private var locale
    @State private var showingCreate = false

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
                                     message: "Time capsules appear once you and your partner are paired.")
                } else if store.isLoading && !store.hasLoaded {
                    ProgressView().frame(maxWidth: .infinity).padding(AppSpacing.lg).accessibilityLabel("Loading capsules")
                } else if store.capsules.isEmpty {
                    StateMessageView(systemImage: "shippingbox", title: "No capsules yet",
                                     message: "Seal notes and photos together, then open them on a day you choose.",
                                     actionTitle: "Create a capsule") { showingCreate = true }
                } else {
                    ForEach(store.capsules) { capsule in
                        NavigationLink { TimeCapsuleDetailView(capsuleID: capsule.id) } label: { row(capsule) }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityHint("Opens the capsule")
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Time capsule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingCreate = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                    .accessibilityLabel("Create capsule")
            }
        }
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .sheet(isPresented: $showingCreate) { CreateCapsuleView() }
    }

    private func rowSubtitle(_ c: TimeCapsule) -> String {
        let n = c.entryCount
        if c.isOpen() { return n == 1 ? L("Open · 1 item") : L("Open · %lld items", n) }
        let d = c.openAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
        return n == 1 ? L("Sealed · opens %@ · 1 item", d) : L("Sealed · opens %@ · %lld items", d, n)
    }

    private func row(_ c: TimeCapsule) -> some View {
        CouplionCard(padding: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: c.isOpen() ? "gift" : "lock.fill").font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                    .frame(width: 44, height: 44)
                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.title).appText(.labelLg)
                    Text(verbatim: rowSubtitle(c))
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
            }
        }
    }
}

struct CreateCapsuleView: View {
    @Environment(TimeCapsuleStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var openAt = TimeCapsule.defaultOpenDate()
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "Name", placeholder: "Our first year", text: $title)
                    CouplionCard(padding: AppSpacing.md) {
                        DatePicker("Opens on", selection: $openAt, in: TimeCapsule.minimumOpenDate()..., displayedComponents: .date)
                            .appText(.labelLg).frame(minHeight: 44)
                    }
                    Label("Everything added to a capsule is visible to both of you once it opens. Until then, contents stay hidden and only the number of items shows.",
                          systemImage: "eye").appText(.bodySm, color: AppColor.onSurfaceVariant)
                    Text("It can’t be opened early. Pick a date at least a week away.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                    if let failure { Text(failure).appText(.bodySm, color: AppColor.error) }
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle("New capsule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.frame(minHeight: 44) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Seal") {
                        Task {
                            failure = nil
                            if await store.create(title: title, openAt: Calendar.current.startOfDay(for: openAt)) { dismiss() }
                            else { failure = store.errorMessage ?? AppError.generic.message }
                        }
                    }
                    .disabled(store.isSaving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).frame(minHeight: 44)
                }
            }
        }
    }
}

struct TimeCapsuleDetailView: View {
    @Environment(TimeCapsuleStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.locale) private var locale
    let capsuleID: UUID
    @State private var text = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var loadFailed = false

    private var capsule: TimeCapsule? { store.capsules.first { $0.id == capsuleID } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                if let capsule {
                    if capsule.isOpen() { openContent(capsule) } else { sealedContent(capsule) }
                } else {
                    StateMessageView(systemImage: "shippingbox", title: "Capsule not found", message: "It may have been removed.")
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle(capsule?.title ?? L("Capsule"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: capsule?.isOpen()) {
            await store.load(session: session)   // re-checks the lock against the server clock
            await store.loadEntries(capsuleID: capsuleID)
        }
        .refreshable {
            await store.load(session: session)
            await store.loadEntries(capsuleID: capsuleID)
        }
    }

    private func sealedContent(_ c: TimeCapsule) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            CouplionCard(background: AppColor.surfaceLow) {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Label("Sealed", systemImage: "lock.fill").appText(.labelLg, color: AppColor.secondary)
                    Text(verbatim: L("Opens %@ (%@)", c.openAt.formatted(Date.FormatStyle(date: .long, time: .omitted).locale(locale)), CountdownText.until(c.openAt))).appText(.bodyMd)
                    Text(verbatim: c.entryCount == 1 ? L("1 item inside. Contents are hidden from both of you until then.")
                                                      : L("%lld items inside. Contents are hidden from both of you until then.", c.entryCount))
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
            }
            .accessibilityElement(children: .combine)

            Text("Add to the capsule").appText(.headlineSm).accessibilityAddTraits(.isHeader)
            TextField("Write a note", text: $text, axis: .vertical)
                .lineLimit(3...8)
                .appText(.bodyMd, color: AppColor.charcoal)
                .padding(14).frame(minHeight: 52)
                .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous).stroke(AppColor.inputBorder, lineWidth: 1))
                .accessibilityLabel("Capsule note")
            if let imageData, let ui = UIImage(data: imageData) {
                Image(uiImage: ui).resizable().scaledToFill().frame(maxWidth: .infinity).frame(height: 180).clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityLabel("Selected photo")
            }
            HStack {
                // Uploaded to the private `capsule-media` bucket when added (per-couple quota is PD-09, still OPEN).
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label(imageData == nil ? L("Add photo") : L("Change photo"), systemImage: "photo").appText(.labelLg, color: AppColor.primaryContainer)
                        .frame(minHeight: 44)
                }
                if imageData != nil {
                    Button("Remove") { imageData = nil; pickerItem = nil }.frame(minHeight: 44).accessibilityLabel("Remove photo")
                }
            }
            if let message = store.errorMessage { Text(message).appText(.bodySm, color: AppColor.error) }
            if loadFailed { Text("Couldn’t load that photo. Try another.").appText(.bodySm, color: AppColor.error) }
            CouplionButton(title: store.isSaving ? "Adding…" : "Add to capsule", systemImage: "plus") {
                Task {
                    if await store.addEntry(to: c.id, text: text, imageData: imageData) { text = ""; imageData = nil; pickerItem = nil }
                }
            }
            .disabled(store.isSaving || (text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && imageData == nil))
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { imageData = data; loadFailed = false }
                else { loadFailed = true }
            }
        }
    }

    @ViewBuilder
    private func openContent(_ c: TimeCapsule) -> some View {
        let items = c.visibleEntries()
        Label(L("Opened %@", c.openAt.formatted(Date.FormatStyle(date: .long, time: .omitted).locale(locale))), systemImage: "gift").appText(.labelLg, color: AppColor.secondary)
        if items.isEmpty {
            StateMessageView(systemImage: "tray", title: "Nothing inside", message: "No one added anything to this capsule.")
        }
        ForEach(items) { e in
            CouplionCard(padding: AppSpacing.md) {
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text(verbatim: L("%@ · %@", e.author == .me ? L("You") : (session.partnerName ?? L("Your partner")), e.addedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))))
                        .appText(.labelMd, color: AppColor.secondary)
                    if let path = e.mediaPath, let media = store.media { CapsulePhoto(path: path, media: media) }
                    if !e.text.isEmpty { Text(e.text).appText(.bodyMd) }
                }
            }
        }
    }
}

/// Loads one capsule photo through short-lived signed URLs (private bucket); cached in Caches.
private struct CapsulePhoto: View {
    let path: String
    let media: ChatMediaService
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityLabel("Photo from capsule")
            } else if failed {
                Label("Couldn’t load this photo", systemImage: "photo").appText(.bodySm, color: AppColor.onSurfaceVariant)
                    .frame(minHeight: 44)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120).accessibilityLabel("Loading photo")
            }
        }
        .task(id: path) {
            do {
                let url = try await media.localFile(for: path)
                if let ui = UIImage(contentsOfFile: url.path) { image = ui } else { failed = true }
            } catch is CancellationError {
            } catch { failed = true }
        }
    }
}

#Preview("List") {
    let store = TimeCapsuleStore(capsules: [
        TimeCapsule(title: "Our first year", openAt: TimeCapsule.defaultOpenDate(), entries: [CapsuleEntry(author: .me, text: "Hi future us")]),
        TimeCapsule(title: "Last summer", openAt: Calendar.current.date(byAdding: .day, value: -3, to: .now)!, entries: [CapsuleEntry(author: .partner, text: "Remember the lake?")])])
    return NavigationStack { TimeCapsuleListView() }.environment(store).environment(SessionStore())
}
#Preview("Empty") { NavigationStack { TimeCapsuleListView() }.environment(TimeCapsuleStore()).environment(SessionStore()) }
#Preview("Create") { CreateCapsuleView().environment(TimeCapsuleStore()) }
