import SwiftUI

/// One goal: animated journey map, summary, history. All figures are user-entered.
struct SavingsGoalDetailView: View {
    let goalID: UUID
    @Environment(SavingsStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playback = JourneyPlayback()
    @State private var showingAdd = false
    @State private var showingEdit = false
    @State private var editing: Contribution?
    @State private var appeared = false

    var body: some View {
        if let goal = store.goal(goalID) {
            content(goal)
        } else if store.isLoading {
            ProgressView().frame(maxWidth: .infinity, minHeight: 160).accessibilityLabel("Loading")
        } else {
            StateMessageView(systemImage: "map", title: "This goal is gone", message: "It may have been deleted by your partner.")
        }
    }

    private func content(_ goal: SavingsGoal) -> some View {
        let saved = store.saved(goal.id)
        let target = Money.fraction(saved, of: goal.targetAmount)
        let entries = store.entries(for: goal.id)
        return ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                if let message = store.errorMessage {
                    MoneyErrorBanner(message: message) { Task { await store.load(session: session) } }
                }
                CouplionCard(padding: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        JourneyMapView(
                            progress: playback.progress,
                            startLabel: L("Start"),
                            endLabel: goal.name,
                            endIcon: goal.icon,
                            caption: playback.caption,
                            accessibilitySummary: summaryA11y(goal, saved: saved))
                        HStack {
                            Text(verbatim: L("%lld%% of the way", Money.percent(saved, of: goal.targetAmount)))
                                .appText(.headlineSm)
                            Spacer()
                            CouplionButton(title: "Replay", variant: .secondary, systemImage: "play.circle", height: 44, expand: false) {
                                playback.replay(steps: replaySteps(goal, entries), final: target, reduceMotion: reduceMotion)
                            }
                            .disabled(entries.isEmpty || playback.isReplaying)
                            .accessibilityLabel("Replay journey")
                        }
                    }
                }

                CouplionButton(title: "Add an entry", systemImage: "plus") { showingAdd = true }

                summary(goal, saved: saved)

                Text("History").appText(.headlineSm).accessibilityAddTraits(.isHeader)
                if entries.isEmpty {
                    StateMessageView(systemImage: "tray", title: "No entries yet",
                                     message: "When you set something aside, add it here and watch the journey move.")
                } else {
                    history(goal, entries)
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .refreshable { await store.load(session: session) }
        .navigationTitle(goal.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingEdit = true } label: { Image(systemName: "pencil").frame(width: 44, height: 44) }
                    .accessibilityLabel("Edit goal")
            }
        }
        .sheet(isPresented: $showingAdd) { ContributionEditor(goal: goal, entry: nil) }
        .sheet(item: $editing) { ContributionEditor(goal: goal, entry: $0) }
        .sheet(isPresented: $showingEdit) { SavingsGoalEditor(goal: goal) }
        .onAppear {
            playback.show(target, animated: !appeared, reduceMotion: reduceMotion)
            appeared = true
        }
        .onChange(of: target) { _, new in
            if !playback.isReplaying { playback.show(new, animated: true, reduceMotion: reduceMotion) }
        }
        .onDisappear { playback.cancel() }
    }

    // MARK: Summary

    private func summary(_ goal: SavingsGoal, saved: Decimal) -> some View {
        let remaining = max(goal.targetAmount - saved, 0)
        let code = goal.currencyCode
        return CouplionCard(padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Summary").appText(.headlineSm).accessibilityAddTraits(.isHeader)
                row(L("Saved"), saved.money(code))
                row(L("Goal"), goal.targetAmount.money(code))
                if saved > goal.targetAmount {
                    row(L("Beyond the goal"), (saved - goal.targetAmount).money(code))
                } else {
                    row(L("Remaining"), remaining.money(code))
                }
                row(session.memberName(.me), store.saved(goal.id, by: .me).money(code))
                row(session.memberName(.partner), store.saved(goal.id, by: .partner).money(code))
                if let td = goal.targetDate {
                    row(L("Target date"), td.appFormatted())
                    if saved >= goal.targetAmount {
                        Text("You have reached your goal.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                    } else if let p = store.projectedDate(for: goal) {
                        Text(verbatim: L("At the current pace, around %@.", p.appFormatted()))
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    } else {
                        Text("A projection will appear once there are a few entries.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).appText(.bodyMd, color: AppColor.onSurfaceVariant)
            Spacer(minLength: 8)
            Text(value).appText(.labelLg).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: History

    private func history(_ goal: SavingsGoal, _ entries: [Contribution]) -> some View {
        let cal = Calendar.current
        let groups = Dictionary(grouping: entries) { cal.startOfDay(for: $0.date) }
        let days = groups.keys.sorted(by: >)
        return VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(days, id: \.self) { day in
                Text(day.appFormatted(date: .complete))
                    .appText(.labelMd, color: AppColor.onSurfaceVariant)
                    .padding(.top, AppSpacing.xs)
                    .accessibilityAddTraits(.isHeader)
                ForEach((groups[day] ?? []).sorted { $0.createdAt > $1.createdAt }) { entry in
                    entryRow(goal, entry)
                }
            }
        }
    }

    private func entryRow(_ goal: SavingsGoal, _ e: Contribution) -> some View {
        Button { editing = e } label: {
            CouplionCard(padding: AppSpacing.md) {
                HStack(alignment: .top, spacing: AppSpacing.md) {
                    Image(systemName: e.isWithdrawal ? "arrow.up.right.circle" : "arrow.down.left.circle")
                        .font(.system(size: 22)).foregroundStyle(e.isWithdrawal ? AppColor.secondary : AppColor.mutedSage)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.isWithdrawal ? L("Withdrawal by %@", session.memberName(e.contributor)) : L("Added by %@", session.memberName(e.contributor)))
                            .appText(.labelLg).multilineTextAlignment(.leading)
                        if !e.note.isEmpty {
                            Text(e.note).appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 8)
                    Text(e.amount.signedMoney(goal.currencyCode)).appText(.labelLg)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit entry")
        .contextMenu {
            Button("Edit") { editing = e }
            Button("Delete", role: .destructive) { store.deleteContribution(e.id) }
        }
    }

    // MARK: Helpers

    private func replaySteps(_ goal: SavingsGoal, _ entries: [Contribution]) -> [JourneyPlayback.Step] {
        var running = Decimal.zero
        return entries.map { e in
            running += e.amount
            let caption = "\(e.date.appFormatted()) · \(e.amount.signedMoney(goal.currencyCode))"
            return .init(target: Money.fraction(running, of: goal.targetAmount), caption: caption)
        }
    }

    private func summaryA11y(_ goal: SavingsGoal, saved: Decimal) -> String {
        let pct = Money.percent(saved, of: goal.targetAmount)
        var s = L("%@ journey. %lld percent of goal, %@ of %@ saved.", goal.name, pct, saved.money(goal.currencyCode), goal.targetAmount.money(goal.currencyCode))
        if saved >= goal.targetAmount { s += " " + L("Goal reached.") }
        return s
    }
}

struct ContributionEditor: View {
    let goal: SavingsGoal
    let entry: Contribution?
    @Environment(SavingsStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var isWithdrawal = false
    @State private var amountText = ""
    @State private var date = Date()
    @State private var who: CoupleMember = .me
    @State private var note = ""
    @State private var confirmDelete = false
    @State private var attempted = false

    private var amount: Decimal? { Money.parse(amountText) }
    private var amountError: String? {
        guard attempted else { return nil }
        guard let a = amount else { return L("Enter a number") }
        guard a > 0 else { return L("Enter an amount above zero") }
        let signed = isWithdrawal ? -a : a
        let ok = store.wouldStayNonNegative(goalID: goal.id, replacing: entry?.amount ?? 0, with: signed)
        return ok ? nil : L("You can't withdraw more than the %@ saved.", store.saved(goal.id).money(goal.currencyCode))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    Picker("Type", selection: $isWithdrawal) {
                        Text("Add").tag(false)
                        Text("Withdraw").tag(true)
                    }
                    .pickerStyle(.segmented)
                    CouplionTextField(title: LocalizedStringKey(L("Amount (%@)", goal.currencyCode)), placeholder: "0", text: $amountText,
                                      errorMessage: amountError, keyboard: .decimalPad)
                    DatePicker("Date", selection: $date, displayedComponents: .date).frame(minHeight: 44)
                    Picker("Who", selection: $who) {
                        Text(session.memberName(.me)).tag(CoupleMember.me)
                        Text(session.memberName(.partner)).tag(CoupleMember.partner)
                    }
                    .pickerStyle(.segmented)
                    CouplionTextField(title: "Note (optional)", placeholder: "e.g. Birthday money", text: $note)
                    CouplionButton(title: entry == nil ? "Add entry" : "Save") { save() }
                    if entry != nil {
                        if confirmDelete {
                            CouplionButton(title: "Delete for both of you", variant: .secondary) {
                                if let entry, store.deleteContribution(entry.id) { dismiss() }
                                else { confirmDelete = false; attempted = true }
                            }
                        } else {
                            CouplionButton(title: "Delete", variant: .ghost) { confirmDelete = true }
                        }
                    }
                }
                .padding(AppSpacing.margin)
            }
            .background(AmbientBackground())
            .navigationTitle(entry == nil ? "New entry" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                guard let entry else { return }
                isWithdrawal = entry.isWithdrawal
                amountText = abs(entry.amount).formatted(.number.grouping(.never).locale(Money.locale))
                date = entry.date; who = entry.contributor; note = entry.note
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        attempted = true
        guard let a = amount, a > 0, amountError == nil else { return }
        let signed = isWithdrawal ? -a : a
        let ok: Bool
        if var entry {
            entry.amount = signed; entry.date = date; entry.contributor = who; entry.note = note
            ok = store.updateContribution(entry)
        } else {
            // createdBy is stamped server-side from the authenticated member.
            ok = store.addContribution(Contribution(goalID: goal.id, date: date, amount: signed, contributor: who, note: note))
        }
        if ok { dismiss() }
    }
}

#Preview {
    let store = SavingsStore()
    let goal = SavingsGoal(name: "Buy a home", targetAmount: 20_000, targetDate: Calendar.current.date(byAdding: .year, value: 2, to: Date()))
    store.addGoal(goal)
    for (i, amt) in [3000, 2500, 1500, -400, 5200].enumerated() {
        store.addContribution(Contribution(goalID: goal.id,
            date: Calendar.current.date(byAdding: .day, value: -(60 - i * 10), to: Date()) ?? Date(),
            amount: Decimal(amt), contributor: i % 2 == 0 ? .me : .partner, note: i == 0 ? "Bonus" : ""))
    }
    return NavigationStack { SavingsGoalDetailView(goalID: goal.id) }
        .environment(store).environment(SessionStore())
}
