import SwiftUI

/// Composer for today's answer. The partner's answer stays hidden until both have answered (server-enforced).
struct DailyAnswerSheet: View {
    @Environment(DailyQuestionStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    private let limit = 2000

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    if let q = store.today {
                        Text("“\(q.text)”").appText(.headlineSm)
                        TextEditor(text: $text)
                            .frame(minHeight: 160)
                            .padding(AppSpacing.sm)
                            .scrollContentBackground(.hidden)
                            .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous).stroke(AppColor.inputBorder, lineWidth: 1))
                            .onChange(of: text) { _, v in if v.count > limit { text = String(v.prefix(limit)) } }
                            .accessibilityLabel("Your answer")
                        Text("Your answer stays hidden from your partner until you have both answered.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        if let message = store.errorMessage {
                            Text(message).appText(.bodySm, color: AppColor.error).accessibilityLabel("Error: \(message)")
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle("Your answer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.frame(minHeight: 44) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.isSubmitting ? L("Saving…") : L("Save")) {
                        Task { if await store.submit(text) { dismiss() } }
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isSubmitting)
                    .frame(minHeight: 44)
                }
            }
            .onAppear { text = store.today?.myAnswer ?? ""; store.errorMessage = nil }
        }
    }
}

/// Past questions that both of you answered.
struct DailyHistoryView: View {
    @Environment(DailyQuestionStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                if !loaded {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 160).accessibilityLabel("Loading")
                } else if let message = store.errorMessage, store.history.isEmpty {
                    StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn’t load past questions", message: LocalizedStringKey(message), actionTitle: "Try again") {
                        Task { await store.loadHistory() }
                    }
                } else if store.history.isEmpty {
                    StateMessageView(systemImage: "text.bubble", title: "No past questions yet",
                                     message: "Questions you have both answered will appear here.")
                } else {
                    ForEach(store.history) { q in
                        CouplionCard(padding: AppSpacing.md) {
                            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                                Text("#\(q.number) · \(q.pack.title)").appText(.labelMd, color: AppColor.warmGray)
                                Text("“\(q.text)”").appText(.labelLg)
                                if let a = q.myAnswer {
                                    Text("You").appText(.labelMd, color: AppColor.secondary)
                                    Text(a).appText(.bodyMd)
                                }
                                if let a = q.partnerAnswer {
                                    Text(session.partnerName ?? L("Your partner")).appText(.labelMd, color: AppColor.secondary)
                                    Text(a).appText(.bodyMd)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Past questions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.frame(minHeight: 44) } }
        .task { await store.loadHistory(); loaded = true }
        .refreshable { await store.loadHistory() }
    }
}
