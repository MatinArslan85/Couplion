import SwiftUI

struct WishItemDetailView: View {
    let itemID: UUID
    @Environment(WishlistStore.self) private var store
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmDelete = false

    private var item: WishItem? { store.items.first { $0.id == itemID } }

    var body: some View {
        ScrollView {
            if let item { content(item) } else {
                StateMessageView(systemImage: "gift", title: "Wish not found", message: "It may have been deleted.")
            }
        }
        .background(AmbientBackground())
        .navigationTitle("Wish")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let item, item.isEditableByMe {
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit") { editing = true }.frame(minHeight: 44)
                }
            }
        }
        .sheet(isPresented: $editing) { if let item { EditWishSheet(item: item) } }
        .confirmationDialog("Delete this wish?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { store.delete(itemID); dismiss() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(item?.owner == .shared ? L("It will be removed for both of you.") : L("This can't be undone."))
        }
    }

    private func content(_ item: WishItem) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                WishThumb(item: item, size: 80)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).appText(.headlineMd)
                    Label(item.category.displayName, systemImage: item.category.symbol)
                        .appText(.labelMd, color: AppColor.onSurfaceVariant)
                }
            }
            CouplionCard(padding: AppSpacing.md) {
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    if let p = item.price { field(L("Price"), p.money(item.currencyCode)) }
                    HStack { Text("Priority").appText(.labelMd, color: AppColor.onSurfaceVariant); Spacer(); PriorityBadge(priority: item.priority) }
                    field(L("List"), item.owner == .me ? L("Mine") : item.owner == .partner ? L("Partner's (read-only)") : L("Shared"))
                    field(L("Status"), item.isGot ? L("Got it") : L("Not yet"))
                    if !item.note.isEmpty { field(L("Note"), item.note) }
                    if let url = item.url { field(L("Link"), url.host() ?? url.absoluteString) }
                    field(L("Added"), L("%@ on %@", creator(item.createdBy), item.createdAt.appFormatted()))
                }
            }
            if let url = item.url, WishValidation.validatedURL(url.absoluteString) != nil {
                CouplionButton(title: "Open link", variant: .secondary, systemImage: "safari") { openURL(url) }
            }
            if item.isEditableByMe {
                CouplionButton(title: item.isGot ? LocalizedStringKey("Mark as not yet") : LocalizedStringKey("Mark as got it"), variant: .soft,
                               systemImage: item.isGot ? "arrow.uturn.backward" : "checkmark.circle") {
                    store.toggleGot(item.id)
                }
                CouplionButton(title: "Delete", variant: .ghost, systemImage: "trash") { confirmDelete = true }
            } else {
                Text("This is your partner's wish. You can view it and open its link.")
                    .appText(.bodySm, color: AppColor.onSurfaceVariant)
            }
        }
        .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
    }

    private func creator(_ m: CoupleMember) -> String { m == .me ? L("You") : L("Your partner") }

    private func field(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).appText(.labelMd, color: AppColor.onSurfaceVariant)
            Text(value).appText(.bodyMd)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct EditWishSheet: View {
    let item: WishItem
    @Environment(WishlistStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var category: WishCategory = .other
    @State private var priceText = ""
    @State private var currency = Money.defaultCurrencyCode
    @State private var linkText = ""
    @State private var priority: WishPriority = .medium
    @State private var note = ""

    private var linkError: String? { WishValidation.isValidOptionalURL(linkText) ? nil : L("Enter a web link starting with http:// or https://") }
    private var priceError: String? { WishValidation.isValidOptionalPrice(priceText) ? nil : L("Enter a valid amount") }
    private var canSave: Bool { WishValidation.isValidTitle(title) && linkError == nil && priceError == nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "Title", placeholder: "What do you wish for?", text: $title,
                                      errorMessage: WishValidation.isValidTitle(title) ? nil : L("A title is required"))
                    Picker("Category", selection: $category) {
                        ForEach(WishCategory.allCases) { Label($0.displayName, systemImage: $0.symbol).tag($0) }
                    }.pickerStyle(.menu).frame(minHeight: 44)
                    CouplionTextField(title: "Price (optional)", placeholder: "0", text: $priceText, errorMessage: priceError, keyboard: .decimalPad)
                    Picker("Currency", selection: $currency) {
                        ForEach(Money.currencyCodes, id: \.self) { Text(Money.currencyName($0)).tag($0) }
                    }.pickerStyle(.menu).frame(minHeight: 44)
                    CouplionTextField(title: "Link (optional)", placeholder: "https://", text: $linkText, systemImage: "link",
                                      errorMessage: linkError, keyboard: .URL)
                    Picker("Priority", selection: $priority) {
                        ForEach(WishPriority.allCases) { Text($0.displayName).tag($0) }
                    }.pickerStyle(.segmented)
                    CouplionTextField(title: "Note (optional)", placeholder: "Size, colour, where to find it", text: $note)
                    CouplionButton(title: "Save") { save() }.disabled(!canSave)
                }
                .padding(AppSpacing.margin)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AmbientBackground())
            .navigationTitle("Edit wish")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                title = item.title; category = item.category; currency = item.currencyCode
                priceText = item.price.map { $0.formatted(.number.grouping(.never).locale(Money.locale)) } ?? ""; linkText = item.url?.absoluteString ?? ""
                priority = item.priority; note = item.note
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var u = item
        u.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        u.category = category; u.price = Money.parse(priceText); u.currencyCode = currency
        u.url = WishValidation.validatedURL(linkText); u.priority = priority; u.note = note
        store.update(u)
        dismiss()
    }
}

#Preview("Mine") {
    let s = WishlistStore.demo
    return NavigationStack { WishItemDetailView(itemID: s.items[0].id) }.environment(s)
}

#Preview("Partner's (read-only)") {
    let s = WishlistStore.demo
    return NavigationStack { WishItemDetailView(itemID: s.items[2].id) }.environment(s)
}
