import SwiftUI

enum WishSegment: String, CaseIterable, Identifiable {
    case mine = "Mine", partner = "Partner's", shared = "Shared"
    var id: String { rawValue }
    var displayName: String {
        switch self { case .mine: L("Mine"); case .partner: L("Partner's"); case .shared: L("Shared") }
    }
    var owner: WishOwner {
        switch self { case .mine: .me; case .partner: .partner; case .shared: .shared }
    }
}

/// Wishlist: Mine (editable), Partner's (read-only), Shared (both edit).
struct WishlistView: View {
    @Environment(WishlistStore.self) private var store
    @Environment(SessionStore.self) private var session
    @State private var segment: WishSegment = .mine
    @State private var category: WishCategory?
    @State private var showingAdd = false

    private var visible: [WishItem] { store.items(for: segment.owner, category: category) }
    private var segmentHasItems: Bool { !store.items(for: segment.owner, category: nil).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Picker("List", selection: $segment) {
                    ForEach(WishSegment.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)

                chips

                if let message = store.errorMessage, !store.items.isEmpty {
                    errorBanner(message)
                }

                if store.isLoading && store.items.isEmpty {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 160).accessibilityLabel("Loading")
                } else if let message = store.errorMessage, store.items.isEmpty, !store.hasLoaded {
                    StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn't load wishes",
                                     message: LocalizedStringKey(message), actionTitle: "Try again") { Task { await store.load(session: session) } }
                } else if visible.isEmpty {
                    emptyState
                } else {
                    ForEach(visible) { item in
                        NavigationLink { WishItemDetailView(itemID: item.id) } label: { row(item) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .navigationTitle("Wishlist")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                    .accessibilityLabel("Add wish")
            }
        }
        .sheet(isPresented: $showingAdd) { AddWishItemView(defaultOwner: segment == .shared ? .shared : .me) }
    }

    private func errorBanner(_ message: String) -> some View {
        CouplionCard(background: AppColor.surfaceLow, padding: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(AppColor.secondary).accessibilityHidden(true)
                Text(message).appText(.bodySm, color: AppColor.onSurfaceVariant)
                Spacer(minLength: 8)
                Button("Retry") { Task { await store.load(session: session) } }.frame(minHeight: 44)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                chip(L("All"), symbol: nil, selected: category == nil) { category = nil }
                ForEach(WishCategory.allCases) { c in
                    chip(c.displayName, symbol: c.symbol, selected: category == c) { category = c }
                }
            }
        }
        .accessibilityLabel("Category filter")
    }

    private func chip(_ title: String, symbol: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title).appText(.labelMd, color: selected ? .white : AppColor.onSurface)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(selected ? AppColor.primaryContainer : AppColor.surfaceLowest, in: Capsule())
            .overlay(Capsule().stroke(AppColor.ghostBorder, lineWidth: 1))
            .foregroundStyle(selected ? Color.white : AppColor.primaryContainer)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var emptyState: some View {
        if segmentHasItems {
            StateMessageView(systemImage: "line.3.horizontal.decrease.circle", title: "Nothing in this category",
                             message: "Try another category.", actionTitle: "Show all", action: { category = nil })
        } else {
            switch segment {
            case .mine:
                StateMessageView(systemImage: "gift", title: "Your wishlist is empty",
                                 message: "Add things you would love. Your partner can see them.",
                                 actionTitle: "Add a wish", action: { showingAdd = true })
            case .partner:
                StateMessageView(systemImage: "person", title: "Nothing here yet",
                                 message: "Your partner hasn't added anything yet.")
            case .shared:
                StateMessageView(systemImage: "person.2", title: "No shared wishes yet",
                                 message: "Add something you both want. Either of you can edit it.",
                                 actionTitle: "Add a wish", action: { showingAdd = true })
            }
        }
    }

    private func row(_ item: WishItem) -> some View {
        CouplionCard(padding: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                WishThumb(item: item, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).appText(.labelLg).strikethrough(item.isGot, color: AppColor.warmGray)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: AppSpacing.sm) {
                        if let price = item.price { Text(price.money(item.currencyCode)).appText(.bodySm, color: AppColor.onSurfaceVariant) }
                        PriorityBadge(priority: item.priority)
                    }
                    if item.isGot {
                        Label("Got it", systemImage: "checkmark.circle.fill").appText(.labelMd, color: AppColor.secondary)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText(item))
        .accessibilityHint("Opens details")
    }

    private func accessibilityText(_ item: WishItem) -> String {
        var parts = [item.title, item.category.displayName]
        if let p = item.price { parts.append(p.money(item.currencyCode)) }
        parts.append(L("%@ priority", item.priority.displayName))
        if item.isGot { parts.append(L("Got it")) }
        return parts.joined(separator: ", ")
    }
}

struct WishThumb: View {
    let item: WishItem
    var size: CGFloat = 56
    var body: some View {
        Group {
            if let d = item.imageData, let ui = UIImage(data: d) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                AppColor.softBlush.overlay(Image(systemName: item.category.symbol).font(.system(size: size * 0.4)).foregroundStyle(AppColor.primaryContainer))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct PriorityBadge: View {
    let priority: WishPriority
    var body: some View {
        Label(priority.displayName, systemImage: priority.symbol)
            .appText(.labelMd, color: AppColor.secondary)
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(AppColor.softBlush, in: Capsule())
            .accessibilityLabel(L("%@ priority", priority.displayName))
    }
}

#Preview {
    NavigationStack { WishlistView() }
        .environment(WishlistStore.demo)
        .environment(SessionStore())
}
