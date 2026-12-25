import SwiftUI

/// Home card: one-tap mood check-in. No streaks. Private unless both partners opt in to sharing.
struct MoodCard: View {
    @Environment(MoodStore.self) private var store
    @Environment(PrivacySettings.self) private var privacy
    @Environment(SessionStore.self) private var session
    @State private var showingSheet = false

    var body: some View {
        let today = store.today()
        CouplionCard {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Label("How are you today?", systemImage: "heart.text.square").appText(.labelMd, color: AppColor.secondary)
                if let today {
                    Label(today.mood.label, systemImage: today.mood.systemImage).appText(.headlineSm)
                    if !today.note.isEmpty { Text(today.note).appText(.bodyMd, color: AppColor.onSurfaceVariant) }
                    Text(privacy.shareMood ? L("Shared with %@ if they share too.", session.partnerName ?? L("your partner")) : L("Private to you."))
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    if let p = store.visiblePartnerMood(settings: privacy) {
                        Label(L("%@: %@", session.partnerName ?? L("Your partner"), p.label), systemImage: p.systemImage).appText(.labelLg, color: AppColor.secondary)
                    }
                    CouplionButton(title: "Edit today’s check-in", variant: .secondary, systemImage: "pencil", height: 44) { showingSheet = true }
                } else {
                    HStack(spacing: AppSpacing.sm) {
                        ForEach(Mood.allCases) { m in
                            Button { store.checkIn(m, note: "") } label: {
                                Image(systemName: m.systemImage).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            }
                            .buttonStyle(PressableScaleStyle())
                            .accessibilityLabel(m.label)
                            .accessibilityHint("Check in as \(m.label)")
                        }
                    }
                }
                if let message = store.errorMessage {
                    Text(message).appText(.bodySm, color: AppColor.error).accessibilityLabel("Error: \(message)")
                }
            }
        }
        .sheet(isPresented: $showingSheet) { MoodCheckInSheet() }
        .task(id: session.coupleID) {
            await privacy.load(session: session)
            await store.load(session: session)
        }
    }
}

struct MoodCheckInSheet: View {
    @Environment(MoodStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var mood: Mood?
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    ForEach(Mood.allCases) { m in
                        Button { mood = m } label: {
                            HStack(spacing: AppSpacing.md) {
                                Image(systemName: m.systemImage).frame(width: 28)
                                Text(m.label).appText(.labelLg)
                                Spacer()
                                if mood == m { Image(systemName: "checkmark") }
                            }
                            .foregroundStyle(AppColor.primaryContainer)
                            .padding(.horizontal, AppSpacing.md).frame(minHeight: 52)
                            .background(mood == m ? AppColor.softBlush : AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous).stroke(AppColor.inputBorder, lineWidth: 1))
                        }
                        .accessibilityLabel(m.label)
                        .accessibilityAddTraits(mood == m ? .isSelected : [])
                    }
                    CouplionTextField(title: "Note (optional)", placeholder: "A few words", text: $note)
                        .onChange(of: note) { _, v in if v.count > 140 { note = String(v.prefix(140)) } }
                    Text("Stays private to you unless you and your partner both turn on mood sharing in Privacy.")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle("Today’s mood")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.frame(minHeight: 44) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { if let mood { store.checkIn(mood, note: note) }; dismiss() }.disabled(mood == nil).frame(minHeight: 44)
                }
            }
            .onAppear { if let t = store.today() { mood = t.mood; note = t.note } }
        }
    }
}

#Preview("Not checked in") {
    MoodCard().padding().environment(MoodStore()).environment(PrivacySettings()).environment(SessionStore())
}
#Preview("Checked in") {
    MoodCard().padding().environment(MoodStore(entries: [MoodEntry(day: .now, mood: .good, note: "Slow morning")]))
        .environment(PrivacySettings()).environment(SessionStore())
}
#Preview("Sheet") { MoodCheckInSheet().environment(MoodStore()) }
