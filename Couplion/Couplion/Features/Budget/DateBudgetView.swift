import SwiftUI

/// Shared monthly "fun & dates" budget with a road-trail map. Manual entry only; no bank connection.
struct DateBudgetView: View {
    @Environment(BudgetStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playback = JourneyPlayback()
    @State private var month = DateBudgetView.startOfMonth(Date())
    @State private var showingSetup = false
    @State private var showingAdd = false
    @State private var editing: BudgetExpense?
    @State private var appeared = false

    static func startOfMonth(_ d: Date) -> Date {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? d
    }

    private var isCurrentMonth: Bool { month >= Self.startOfMonth(Date()) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                if let message = store.errorMessage, store.budget != nil || !store.expenses.isEmpty {
                    MoneyErrorBanner(message: message) { Task { await store.load(session: session) } }
                }
                if store.isLoading && store.budget == nil {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 160).accessibilityLabel("Loading")
                } else if let message = store.errorMessage, store.budget == nil, !store.hasLoaded {
                    StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn't load your budget",
                                     message: LocalizedStringKey(message), actionTitle: "Try again") { Task { await store.load(session: session) } }
                } else if let budget = store.budget {
                    monthSwitcher
                    mapCard(budget)
                    CouplionButton(title: "Add an expense", systemImage: "plus") { showingAdd = true }
                    split(budget)
                    Text("Expenses").appText(.headlineSm).accessibilityAddTraits(.isHeader)
                    let list = store.expenses(in: month)
                    if list.isEmpty {
                        StateMessageView(systemImage: "tray", title: "Nothing logged this month",
                                         message: "Dinners, trips, small gifts. Add them when you like.")
                    } else {
                        ForEach(list.reversed()) { expenseRow($0, budget) }
                    }
                } else {
                    StateMessageView(
                        systemImage: "road.lanes",
                        title: "No date budget yet",
                        message: "Set a monthly amount for fun and dates. You enter everything yourselves; nothing connects to a bank.",
                        actionTitle: "Set a monthly amount",
                        action: { showingSetup = true })
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .navigationTitle("Date Budget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.budget != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingSetup = true } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44) }
                        .accessibilityLabel("Edit monthly amount")
                }
            }
        }
        .sheet(isPresented: $showingSetup) { BudgetSetupEditor() }
        .sheet(isPresented: $showingAdd) { if let b = store.budget { ExpenseEditor(budget: b, expense: nil, defaultMonth: month) } }
        .sheet(item: $editing) { e in if let b = store.budget { ExpenseEditor(budget: b, expense: e, defaultMonth: month) } }
        .onAppear { refresh(animated: !appeared); appeared = true }
        .onChange(of: displayTarget) { _, _ in if !playback.isReplaying { refresh(animated: true) } }
        .onChange(of: month) { _, _ in playback.cancel(); refresh(animated: true) }
        .onDisappear { playback.cancel() }
    }

    // MARK: Derived

    private var displayTarget: Double {
        guard let b = store.budget else { return 0 }
        return Money.fraction(store.spent(in: month), of: b.monthlyAmount)
    }

    private func refresh(animated: Bool) {
        playback.show(displayTarget, animated: animated, reduceMotion: reduceMotion)
    }

    private enum Status { case onTrack, near, over }
    private func status(_ budget: MonthlyDateBudget) -> Status {
        let spent = store.spent(in: month)
        if spent > budget.monthlyAmount { return .over }
        if budget.monthlyAmount > 0, spent / budget.monthlyAmount >= 0.8 { return .near }
        return .onTrack
    }

    private func statusText(_ budget: MonthlyDateBudget) -> String {
        let spent = store.spent(in: month)
        let code = budget.currencyCode
        switch status(budget) {
        case .onTrack: return L("%@ left this month", (budget.monthlyAmount - spent).money(code))
        case .near: return L("Getting close: %@ left", (budget.monthlyAmount - spent).money(code))
        case .over: return L("Over the monthly amount by %@", (spent - budget.monthlyAmount).money(code))
        }
    }

    private func statusTint(_ budget: MonthlyDateBudget) -> Color {
        switch status(budget) {
        case .onTrack: AppColor.deepBurgundy
        case .near: AppColor.softGold
        case .over: AppColor.secondary
        }
    }

    // MARK: Pieces

    private var monthSwitcher: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                .accessibilityLabel("Previous month")
            Spacer()
            Text(month.appFormatted(Date.FormatStyle().month(.wide).year())).appText(.headlineSm)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                .disabled(isCurrentMonth)
                .accessibilityLabel("Next month")
        }
    }

    private func shift(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .month, value: delta, to: month) { month = Self.startOfMonth(d) }
    }

    private func mapCard(_ budget: MonthlyDateBudget) -> some View {
        let spent = store.spent(in: month)
        let code = budget.currencyCode
        let pct = Money.percent(spent, of: budget.monthlyAmount)
        let a11y = L("%@ road trail. %lld percent of the monthly amount used, %@ of %@. %@.", month.appFormatted(Date.FormatStyle().month(.wide)), pct, spent.money(code), budget.monthlyAmount.money(code), statusText(budget))
        return CouplionCard(padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                JourneyMapView(
                    progress: playback.progress,
                    milestones: [0.25, 0.5, 0.75],
                    style: .road,
                    startLabel: L("Start of month"),
                    endLabel: L("Monthly amount"),
                    endIcon: "flag.checkered",
                    caption: playback.caption,
                    accessibilitySummary: a11y,
                    celebratesCompletion: false,
                    routeTint: statusTint(budget))
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: L("%@ of %@", spent.money(code), budget.monthlyAmount.money(code))).appText(.headlineSm)
                    Spacer()
                    CouplionButton(title: "Replay", variant: .secondary, systemImage: "play.circle", height: 44, expand: false) {
                        playback.replay(steps: replaySteps(budget), final: displayTarget, reduceMotion: reduceMotion)
                    }
                    .disabled(store.expenses(in: month).isEmpty || playback.isReplaying)
                    .accessibilityLabel("Replay month")
                }
                // Text status so meaning never depends on colour alone.
                Label(statusText(budget), systemImage: status(budget) == .over ? "exclamationmark.circle" : (status(budget) == .near ? "circle.lefthalf.filled" : "checkmark.circle"))
                    .appText(.bodyMd, color: AppColor.onSurfaceVariant)
            }
        }
    }

    private func split(_ budget: MonthlyDateBudget) -> some View {
        let code = budget.currencyCode
        return CouplionCard(padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Who paid").appText(.headlineSm).accessibilityAddTraits(.isHeader)
                splitRow(session.memberName(.me), store.spent(in: month, by: .me).money(code))
                splitRow(session.memberName(.partner), store.spent(in: month, by: .partner).money(code))
            }
        }
    }

    private func splitRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).appText(.bodyMd, color: AppColor.onSurfaceVariant)
            Spacer()
            Text(value).appText(.labelLg)
        }
        .accessibilityElement(children: .combine)
    }

    private func expenseRow(_ e: BudgetExpense, _ budget: MonthlyDateBudget) -> some View {
        Button { editing = e } label: {
            CouplionCard(padding: AppSpacing.md) {
                HStack(alignment: .top, spacing: AppSpacing.md) {
                    Image(systemName: e.category.icon).font(.system(size: 20)).foregroundStyle(AppColor.primaryContainer)
                        .frame(width: 44, height: 44)
                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.category.displayName).appText(.labelLg)
                        Text(verbatim: L("%@ · paid by %@", e.date.appFormatted(), session.memberName(e.paidBy)))
                            .appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.leading)
                        if !e.linkedTitle.isEmpty {
                            Text("For: \(e.linkedTitle)").appText(.labelMd, color: AppColor.secondary).multilineTextAlignment(.leading)
                        }
                        if !e.note.isEmpty {
                            Text(e.note).appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 8)
                    Text(e.amount.money(budget.currencyCode)).appText(.labelLg)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit expense")
        .contextMenu {
            Button("Edit") { editing = e }
            Button("Delete", role: .destructive) { store.delete(e.id) }
        }
    }

    private func replaySteps(_ budget: MonthlyDateBudget) -> [JourneyPlayback.Step] {
        var running = Decimal.zero
        return store.expenses(in: month).map { e in
            running += e.amount
            let caption = "\(e.date.appFormatted()) · \(e.category.displayName) \(e.amount.money(budget.currencyCode))"
            return .init(target: Money.fraction(running, of: budget.monthlyAmount), caption: caption)
        }
    }
}

// MARK: - Editors

struct BudgetSetupEditor: View {
    @Environment(BudgetStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var currency = Money.defaultCurrencyCode
    @State private var attempted = false

    private var amount: Decimal? { Money.parse(amountText) }
    private var error: String? {
        guard attempted else { return nil }
        guard let a = amount else { return L("Enter a number") }
        return a > 0 ? nil : L("Enter an amount above zero")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "Monthly amount for fun and dates", placeholder: "0", text: $amountText,
                                      errorMessage: error, keyboard: .decimalPad)
                    CurrencyPicker(code: $currency)
                    Text("Changing the amount applies to every month you browse.")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    CouplionButton(title: "Save") {
                        attempted = true
                        guard let a = amount, a > 0 else { return }
                        // createdBy is stamped server-side.
                        store.setBudget(MonthlyDateBudget(monthlyAmount: a, currencyCode: currency))
                        dismiss()
                    }
                }
                .padding(AppSpacing.margin)
            }
            .background(AmbientBackground())
            .navigationTitle("Monthly amount")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                if let b = store.budget {
                    amountText = b.monthlyAmount.formatted(.number.grouping(.never).locale(Money.locale)); currency = b.currencyCode
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct ExpenseEditor: View {
    let budget: MonthlyDateBudget
    let expense: BudgetExpense?
    let defaultMonth: Date
    @Environment(BudgetStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var date = Date()
    @State private var category: ExpenseCategory = .dinner
    @State private var paidBy: CoupleMember = .me
    @State private var note = ""
    @State private var linked = ""
    @State private var confirmDelete = false
    @State private var attempted = false

    private var amount: Decimal? { Money.parse(amountText) }
    private var error: String? {
        guard attempted else { return nil }
        guard let a = amount else { return L("Enter a number") }
        return a > 0 ? nil : L("Enter an amount above zero")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: LocalizedStringKey(L("Amount (%@)", budget.currencyCode)), placeholder: "0", text: $amountText,
                                      errorMessage: error, keyboard: .decimalPad)
                    DatePicker("Date", selection: $date, displayedComponents: .date).frame(minHeight: 44)
                    HStack {
                        Text("Category").appText(.bodyMd)
                        Spacer()
                        Picker("Category", selection: $category) {
                            ForEach(ExpenseCategory.allCases) { Label($0.displayName, systemImage: $0.icon).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    .frame(minHeight: 44)
                    Picker("Who paid", selection: $paidBy) {
                        Text(session.memberName(.me)).tag(CoupleMember.me)
                        Text(session.memberName(.partner)).tag(CoupleMember.partner)
                    }
                    .pickerStyle(.segmented)
                    CouplionTextField(title: "Note (optional)", placeholder: "e.g. Tapas near the river", text: $note)
                    CouplionTextField(title: "Linked date idea or event (optional)", placeholder: "Type its title", text: $linked)
                    CouplionButton(title: expense == nil ? "Add expense" : "Save") { save() }
                    if expense != nil {
                        if confirmDelete {
                            CouplionButton(title: "Delete for both of you", variant: .secondary) {
                                if let expense { store.delete(expense.id) }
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
            .navigationTitle(expense == nil ? "New expense" : "Edit expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                if let e = expense {
                    amountText = e.amount.formatted(.number.grouping(.never).locale(Money.locale))
                    date = e.date; category = e.category; paidBy = e.paidBy; note = e.note; linked = e.linkedTitle
                } else if !Calendar.current.isDate(Date(), equalTo: defaultMonth, toGranularity: .month) {
                    date = defaultMonth   // browsing a past month: default to its first day
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        attempted = true
        guard let a = amount, a > 0 else { return }
        let l = linked.trimmingCharacters(in: .whitespacesAndNewlines)
        if var expense {
            expense.amount = a; expense.date = date; expense.category = category
            expense.paidBy = paidBy; expense.note = note; expense.linkedTitle = l
            store.update(expense)
        } else {
            // createdBy is stamped server-side.
            store.add(BudgetExpense(date: date, amount: a, category: category, paidBy: paidBy, note: note, linkedTitle: l))
        }
        dismiss()
    }
}

#Preview {
    let store = BudgetStore()
    store.setBudget(MonthlyDateBudget(monthlyAmount: 300, currencyCode: Money.defaultCurrencyCode))
    let cal = Calendar.current
    for (i, amt) in [85, 60, 95, 40].enumerated() {
        store.add(BudgetExpense(date: cal.date(byAdding: .day, value: -i, to: Date()) ?? Date(),
                                amount: Decimal(amt), category: ExpenseCategory.allCases[i % 5], paidBy: i % 2 == 0 ? .me : .partner,
                                note: "", linkedTitle: i == 0 ? "Sunset picnic" : ""))
    }
    return NavigationStack { DateBudgetView() }
        .environment(store).environment(SessionStore())
}
