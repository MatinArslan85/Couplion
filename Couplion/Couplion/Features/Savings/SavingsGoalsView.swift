import SwiftUI

/// List of shared savings goals. Manual entry only; no bank connection.
struct SavingsGoalsView: View {
    @Environment(SavingsStore.self) private var store
    @Environment(SessionStore.self) private var session
    @State private var showingAdd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                if let message = store.errorMessage, !store.goals.isEmpty {
                    MoneyErrorBanner(message: message) { Task { await store.load(session: session) } }
                }
                if store.isLoading && store.goals.isEmpty {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 160).accessibilityLabel("Loading")
                } else if let message = store.errorMessage, store.goals.isEmpty, !store.hasLoaded {
                    StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn't load your journeys",
                                     message: LocalizedStringKey(message), actionTitle: "Try again") { Task { await store.load(session: session) } }
                } else if store.goals.isEmpty {
                    StateMessageView(
                        systemImage: "map",
                        title: "No savings journeys yet",
                        message: "Pick something you are saving towards together. You add the amounts yourselves; nothing connects to a bank.",
                        actionTitle: "Start a journey",
                        action: { showingAdd = true })
                } else {
                    ForEach(store.goals) { goal in
                        NavigationLink { SavingsGoalDetailView(goalID: goal.id) } label: { card(goal) }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityHint("Opens this journey")
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .navigationTitle("Savings Journey")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                    .accessibilityLabel("New savings goal")
            }
        }
        .sheet(isPresented: $showingAdd) { SavingsGoalEditor(goal: nil) }
    }

    private func card(_ goal: SavingsGoal) -> some View {
        let saved = store.saved(goal.id)
        let pct = Money.percent(saved, of: goal.targetAmount)
        return CouplionCard(padding: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: goal.icon).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                    .frame(width: 44, height: 44)
                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.name).appText(.labelLg)
                    Text(verbatim: L("%@ of %@ · %lld%%", saved.money(goal.currencyCode), goal.targetAmount.money(goal.currencyCode), pct))
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
            }
        }
    }
}

/// Inline error banner with retry, shared by the Savings and Budget screens.
struct MoneyErrorBanner: View {
    let message: String
    let retry: () -> Void
    var body: some View {
        CouplionCard(background: AppColor.surfaceLow, padding: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(AppColor.secondary).accessibilityHidden(true)
                Text(message).appText(.bodySm, color: AppColor.onSurfaceVariant)
                Spacer(minLength: 8)
                Button("Retry", action: retry).frame(minHeight: 44)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct SavingsGoalEditor: View {
    let goal: SavingsGoal?
    @Environment(SavingsStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var icon = "house"
    @State private var amountText = ""
    @State private var currency = Money.defaultCurrencyCode
    @State private var hasDate = false
    @State private var date = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    @State private var confirmDelete = false
    @State private var attempted = false

    private var amount: Decimal? { Money.parse(amountText) }
    private var amountError: String? {
        guard attempted || !amountText.isEmpty else { return nil }
        guard let a = amount else { return L("Enter a number") }
        return a > 0 ? nil : L("Target must be more than zero")
    }
    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (amount ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "Goal name", placeholder: "e.g. Buy a home", text: $name)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Icon").appText(.labelMd, color: AppColor.onSurfaceVariant)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: AppSpacing.sm) {
                                ForEach(SavingsStore.goalIcons, id: \.self) { sym in
                                    Button { icon = sym } label: {
                                        Image(systemName: sym).font(.system(size: 20))
                                            .foregroundStyle(icon == sym ? .white : AppColor.primaryContainer)
                                            .frame(width: 44, height: 44)
                                            .background(icon == sym ? AppColor.primaryContainer : AppColor.softBlush, in: Circle())
                                    }
                                    .accessibilityLabel(SavingsStore.iconName(sym))
                                    .accessibilityAddTraits(icon == sym ? .isSelected : [])
                                }
                            }
                        }
                    }
                    CouplionTextField(title: "Target amount", placeholder: "0", text: $amountText, errorMessage: amountError, keyboard: .decimalPad)
                    CurrencyPicker(code: $currency)
                    Toggle("Target date (optional)", isOn: $hasDate).appText(.bodyMd).frame(minHeight: 44)
                    if hasDate {
                        DatePicker("Target date", selection: $date, displayedComponents: .date)
                    }
                    CouplionButton(title: goal == nil ? "Start journey" : "Save") { save() }
                    if goal != nil {
                        if confirmDelete {
                            CouplionButton(title: "Delete goal and its entries for both of you", variant: .secondary) {
                                if let goal { store.deleteGoal(goal.id) }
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
            .navigationTitle(goal == nil ? "New goal" : "Edit goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                guard let goal else { return }
                name = goal.name; icon = goal.icon; currency = goal.currencyCode
                amountText = goal.targetAmount.formatted(.number.grouping(.never).locale(Money.locale))
                if let d = goal.targetDate { hasDate = true; date = d }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        attempted = true
        guard valid, let amount else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if var goal {
            goal.name = trimmed; goal.icon = icon; goal.targetAmount = amount
            goal.currencyCode = currency; goal.targetDate = hasDate ? date : nil
            store.updateGoal(goal)
        } else {
            store.addGoal(SavingsGoal(name: trimmed, icon: icon, targetAmount: amount,
                                      targetDate: hasDate ? date : nil, currencyCode: currency))
        }
        dismiss()
    }
}

/// Currency menu. Defaults come from the device locale (see `Money.defaultCurrencyCode`).
struct CurrencyPicker: View {
    @Binding var code: String
    var body: some View {
        HStack {
            Text("Currency").appText(.bodyMd)
            Spacer()
            Picker("Currency", selection: $code) {
                ForEach(Money.currencyCodes, id: \.self) { Text(Money.currencyName($0)).tag($0) }
            }
            .pickerStyle(.menu)
        }
        .frame(minHeight: 44)
    }
}

#Preview {
    let store = SavingsStore()
    store.addGoal(SavingsGoal(name: "Buy a home", targetAmount: 50_000))
    return NavigationStack { SavingsGoalsView() }
        .environment(store)
}
