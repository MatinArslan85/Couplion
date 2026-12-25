import SwiftUI
import LinkPresentation
import UniformTypeIdentifiers

struct AddWishItemView: View {
    enum Mode: String, CaseIterable, Identifiable { case manual = "Manual", link = "From link"; var id: String { rawValue }
        var displayName: String { self == .manual ? L("Manual") : L("From link") } }

    var defaultOwner: WishOwner = .me
    @Environment(WishlistStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Mode = .manual
    @State private var title = ""
    @State private var category: WishCategory = .other
    @State private var priceText = ""
    @State private var currency = Money.defaultCurrencyCode
    @State private var linkText = ""
    @State private var priority: WishPriority = .medium
    @State private var note = ""
    @State private var owner: WishOwner = .me
    @State private var imageData: Data?
    @State private var isFetching = false
    @State private var fetchMessage: String?
    @State private var attempted = false

    private var validURL: URL? { WishValidation.validatedURL(linkText) }
    private var linkError: String? {
        let t = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty || validURL != nil ? nil : L("Enter a web link starting with http:// or https://")
    }
    private var priceError: String? { WishValidation.isValidOptionalPrice(priceText) ? nil : L("Enter a valid amount") }
    private var titleError: String? { attempted && !WishValidation.isValidTitle(title) ? L("A title is required") : nil }
    private var canSave: Bool {
        WishValidation.isValidTitle(title) && linkError == nil && priceError == nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    Picker("Mode", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if mode == .link { linkSection }

                    CouplionTextField(title: "Title", placeholder: "What do you wish for?", text: $title, errorMessage: titleError)
                    categoryPicker
                    priceRow
                    if mode == .manual {
                        CouplionTextField(title: "Link (optional)", placeholder: "https://", text: $linkText,
                                          systemImage: "link", errorMessage: linkError, keyboard: .URL)
                    }
                    priorityPicker
                    CouplionTextField(title: "Note (optional)", placeholder: "Size, colour, where to find it", text: $note)
                    ownerPicker

                    CouplionButton(title: "Add to wishlist") {
                        attempted = true
                        guard canSave else { return }
                        save()
                    }
                    .opacity(canSave ? 1 : 0.6)
                }
                .padding(AppSpacing.margin)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AmbientBackground())
            .navigationTitle("Add wish")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear { owner = defaultOwner == .partner ? .me : defaultOwner }
        }
        .presentationDetents([.large])
    }

    // MARK: Link mode

    private var linkSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            CouplionTextField(title: "Link", placeholder: "https://", text: $linkText, systemImage: "link",
                              errorMessage: linkError, keyboard: .URL)
            if let host = validURL?.host() {
                Label(host, systemImage: "globe").appText(.labelMd, color: AppColor.onSurfaceVariant)
            }
            HStack(spacing: AppSpacing.sm) {
                CouplionButton(title: "Paste", variant: .secondary, systemImage: "doc.on.clipboard", expand: false) {
                    // Clipboard is read only on this explicit tap.
                    if let s = UIPasteboard.general.string { linkText = s.trimmingCharacters(in: .whitespacesAndNewlines) }
                }
                CouplionButton(title: "Fetch details", variant: .soft, isLoading: isFetching) {
                    Task { await fetch() }
                }
                .disabled(validURL == nil || isFetching)
            }
            Text("Fetching details contacts the website, which reveals your IP address to it. Nothing is fetched unless you tap.")
                .appText(.bodySm, color: AppColor.onSurfaceVariant)
            if let fetchMessage {
                Text(fetchMessage).appText(.bodySm, color: AppColor.secondary)
                    .accessibilityAddTraits(.isStaticText)
            }
        }
    }

    @MainActor private func fetch() async {
        guard let url = validURL else { return }
        isFetching = true; fetchMessage = nil
        defer { isFetching = false }
        let provider = LPMetadataProvider()
        provider.timeout = 10
        do {
            let md = try await provider.startFetchingMetadata(for: url)
            if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let t = md.title { title = t }
            if let img = md.imageProvider ?? md.iconProvider, let data = await loadImageData(img) { imageData = data }
            fetchMessage = md.title == nil ? L("No title found. Please fill in the details below.") : L("Details filled in. You can edit them.")
        } catch {
            fetchMessage = L("Couldn't fetch details. Please enter them manually below.")
        }
    }

    private func loadImageData(_ provider: NSItemProvider) async -> Data? {
        guard provider.canLoadObject(ofClass: UIImage.self) else { return nil }
        let image: UIImage? = await withCheckedContinuation { cont in
            _ = provider.loadObject(ofClass: UIImage.self) { obj, _ in cont.resume(returning: obj as? UIImage) }
        }
        return image?.jpegData(compressionQuality: 0.7)
    }

    // MARK: Fields

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Category").appText(.labelMd, color: AppColor.onSurfaceVariant)
            Picker("Category", selection: $category) {
                ForEach(WishCategory.allCases) { Label($0.displayName, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
        }
    }

    private var priceRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            CouplionTextField(title: "Price (optional)", placeholder: "0", text: $priceText, errorMessage: priceError, keyboard: .decimalPad)
            Picker("Currency", selection: $currency) {
                ForEach(Money.currencyCodes, id: \.self) { Text(Money.currencyName($0)).tag($0) }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
        }
    }

    private var priorityPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Priority").appText(.labelMd, color: AppColor.onSurfaceVariant)
            Picker("Priority", selection: $priority) {
                ForEach(WishPriority.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var ownerPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Add to").appText(.labelMd, color: AppColor.onSurfaceVariant)
            Picker("Add to", selection: $owner) {
                Text("Mine").tag(WishOwner.me)
                Text("Shared").tag(WishOwner.shared)
            }
            .pickerStyle(.segmented)
            Text(owner == .shared ? L("Either of you can edit or delete shared wishes.") : L("Your partner can see this but not change it."))
                .appText(.bodySm, color: AppColor.onSurfaceVariant)
        }
    }

    private func save() {
        let trimmed = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        store.add(WishItem(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines), category: category,
            price: Money.parse(priceText), currencyCode: currency,
            url: trimmed.isEmpty ? nil : WishValidation.validatedURL(trimmed),
            note: note, priority: priority, owner: owner, imageData: imageData))
        dismiss()
    }
}

#Preview {
    AddWishItemView().environment(WishlistStore())
}
