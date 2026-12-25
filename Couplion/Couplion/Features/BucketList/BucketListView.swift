import SwiftUI

/// Shared bucket list. Both partners can add, edit, complete and delete.
struct BucketListView: View {
    @Environment(BucketListStore.self) private var store
    @Environment(SessionStore.self) private var session
    @State private var filter: BucketFilter = .all
    @State private var editing: BucketItem?
    @State private var showingAdd = false

    private var visible: [BucketItem] {
        switch filter {
        case .all: store.items
        case .todo: store.items.filter { !$0.isDone }
        case .done: store.items.filter(\.isDone)
        }
    }

    private func name(_ m: CoupleMember) -> String {
        session.memberName(m)
    }

    private var emptyTitle: String {
        if store.items.isEmpty { return L("Nothing here yet") }
        return filter == .done ? L("No done items") : L("No to-do items")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Picker("Filter", selection: $filter) {
                    ForEach(BucketFilter.allCases) { Text($0.displayName).tag($0) }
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

                if session.coupleID == nil {
                    StateMessageView(systemImage: "person.2", title: "Pair up first",
                                     message: "Your shared bucket list appears once you and your partner are paired.")
                } else if store.isLoading && !store.hasLoaded {
                    ProgressView().frame(maxWidth: .infinity).padding(AppSpacing.lg).accessibilityLabel("Loading bucket list")
                } else if visible.isEmpty {
                    StateMessageView(
                        systemImage: "list.star",
                        title: LocalizedStringKey(emptyTitle),
                        message: store.items.isEmpty ? "Add something you would love to do together, big or small." : "Try another filter.",
                        actionTitle: store.items.isEmpty ? "Add an item" : nil,
                        action: { showingAdd = true })
                } else {
                    ForEach(visible) { row($0) }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Bucket list")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                    .accessibilityLabel("Add item")
            }
        }
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .sheet(isPresented: $showingAdd) { BucketItemEditor(item: nil) }
        .sheet(item: $editing) { BucketItemEditor(item: $0) }
    }

    private func row(_ item: BucketItem) -> some View {
        CouplionCard(padding: AppSpacing.md) {
            HStack(alignment: .top, spacing: AppSpacing.md) {
                Button { store.toggleDone(item.id) } label: {
                    Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 26))
                        .foregroundStyle(item.isDone ? AppColor.mutedSage : AppColor.warmGray)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(item.isDone ? L("Mark %@ as to do", item.title) : L("Mark %@ as done", item.title))

                Button { editing = item } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).appText(.labelLg).strikethrough(item.isDone, color: AppColor.warmGray)
                            .multilineTextAlignment(.leading)
                        if !item.note.isEmpty {
                            Text(item.note).appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.leading)
                        }
                        if item.isDone, let by = item.completedBy, let at = item.completedAt {
                            Text(verbatim: L("Done by %@ on %@", name(by), at.appFormatted()))
                                .appText(.labelMd, color: AppColor.secondary)
                        } else {
                            Text("Added by \(name(item.addedBy))").appText(.labelMd, color: AppColor.warmGray)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edit item")
            }
        }
        .contextMenu {
            Button("Edit") { editing = item }
            Button("Delete", role: .destructive) { store.delete(item.id) }
        }
    }
}

struct BucketItemEditor: View {
    let item: BucketItem?
    @Environment(BucketListStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var note = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "What would you love to do?", placeholder: "e.g. See the northern lights", text: $title)
                    CouplionTextField(title: "Note (optional)", placeholder: "Where, when, why", text: $note)
                    CouplionButton(title: item == nil ? "Add to list" : "Save") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if item != nil {
                        if confirmDelete {
                            CouplionButton(title: "Delete for both of you", variant: .secondary) {
                                if let item { store.delete(item.id) }
                                dismiss()
                            }
                        } else {
                            CouplionButton(title: "Delete", variant: .ghost) { confirmDelete = true }
                        }
                    }
                }
                .padding(AppSpacing.margin)
            }
            .background(AmbientBackground())
            .navigationTitle(item == nil ? "New item" : "Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear { title = item?.title ?? ""; note = item?.note ?? "" }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        if var item {
            item.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            item.note = note
            store.update(item)
        } else {
            store.add(title: title, note: note)
        }
        dismiss()
    }
}

#Preview {
    NavigationStack { BucketListView() }
        .environment(BucketListStore())
        .environment(SessionStore())
}
