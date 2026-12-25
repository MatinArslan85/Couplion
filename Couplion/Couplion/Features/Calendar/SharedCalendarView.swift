import SwiftUI

struct SharedCalendarView: View {
    @Environment(CoupleEventStore.self) private var store
    @Environment(SessionStore.self) private var session
    @State private var mode = 0 // 0 month, 1 agenda
    @State private var month = Date()
    @State private var selected = Date()
    @State private var editing: CoupleEvent?
    @State private var showingAdd = false

    private var cal: Calendar {
        var c = Calendar.current
        let first = c.firstWeekday
        c.locale = Money.locale
        c.firstWeekday = first
        return c
    }

    /// Very short weekday symbols starting at the calendar's first weekday.
    private var weekdaySymbols: [String] {
        let s = cal.veryShortWeekdaySymbols
        let start = cal.firstWeekday - 1
        return Array(s[start...] + s[..<start])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Picker("View", selection: $mode) {
                    Text("Month").tag(0)
                    Text("Agenda").tag(1)
                }
                .pickerStyle(.segmented)

                if let message = store.errorMessage, store.hasLoaded || !store.events.isEmpty {
                    errorBanner(message)
                }

                if store.isLoading && store.events.isEmpty {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 160).accessibilityLabel("Loading")
                } else if let message = store.errorMessage, !store.hasLoaded, store.events.isEmpty {
                    StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn't load the calendar",
                                     message: LocalizedStringKey(message), actionTitle: "Try again") { Task { await store.load(session: session) } }
                } else if mode == 0 { monthView } else { agenda }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                    .accessibilityLabel("Add event")
            }
        }
        .sheet(isPresented: $showingAdd) { EventEditor(event: nil, defaultDate: selected) }
        .sheet(item: $editing) { EventEditor(event: $0, defaultDate: $0.date) }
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

    // MARK: Month

    private var monthView: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                    .accessibilityLabel("Previous month")
                Spacer()
                Text(month.appFormatted(Date.FormatStyle().month(.wide).year())).appText(.headlineSm).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    .accessibilityLabel("Next month")
            }
            let cols = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: cols, spacing: 2) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, s in
                    Text(s).appText(.labelSm, color: AppColor.warmGray).accessibilityHidden(true)
                }
                ForEach(Array(days().enumerated()), id: \.offset) { _, day in
                    if let day { dayCell(day) } else { Color.clear.frame(height: 44) }
                }
            }
            Text(selected.appFormatted(date: .complete)).appText(.headlineSm).accessibilityAddTraits(.isHeader)
            let list = store.events(on: selected)
            if list.isEmpty {
                CouplionCard(background: AppColor.surfaceLow, padding: AppSpacing.md) {
                    Text("Nothing planned this day.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
            } else {
                ForEach(list) { eventRow($0, date: selected) }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let isSel = cal.isDate(day, inSameDayAs: selected)
        let has = !store.events(on: day).isEmpty
        return Button { selected = day } label: {
            VStack(spacing: 2) {
                Text("\(cal.component(.day, from: day))")
                    .appText(.labelLg, color: isSel ? .white : AppColor.onSurface)
                Circle().fill(has ? (isSel ? Color.white : AppColor.mutedRose) : .clear).frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSel ? AppColor.primaryContainer : .clear, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(has ? L("%@, has events", day.appFormatted(date: .complete)) : day.appFormatted(date: .complete))
        .accessibilityAddTraits(isSel ? .isSelected : [])
    }

    private func days() -> [Date?] {
        guard let start = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let range = cal.range(of: .day, in: .month, for: start) else { return [] }
        let lead = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    private func shift(_ n: Int) {
        if let d = cal.date(byAdding: .month, value: n, to: month) { month = d }
    }

    // MARK: Agenda

    @ViewBuilder private var agenda: some View {
        let items = store.upcoming
        if items.isEmpty {
            StateMessageView(systemImage: "calendar", title: "Nothing coming up",
                             message: "Add a date, trip or anniversary to look forward to.",
                             actionTitle: "Add event") { showingAdd = true }
        } else {
            ForEach(items, id: \.event.id) { eventRow($0.event, date: $0.date) }
        }
    }

    private func eventRow(_ e: CoupleEvent, date: Date) -> some View {
        Button { editing = e } label: {
            CouplionCard(padding: AppSpacing.md) {
                HStack(spacing: AppSpacing.md) {
                    Image(systemName: e.type.icon).font(.system(size: 20)).foregroundStyle(AppColor.primaryContainer)
                        .frame(width: 44, height: 44)
                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.title).appText(.labelLg).multilineTextAlignment(.leading)
                        Text(verbatim: e.repeatsYearly && e.type == .anniversary
                             ? L("%@ · %@ · every year", e.type.displayName, date.appFormatted(time: .shortened))
                             : "\(e.type.displayName) · \(date.appFormatted(time: .shortened))")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                    Spacer(minLength: 8)
                    if e.myReminder != .none { Image(systemName: "bell").foregroundStyle(AppColor.warmGray).accessibilityHidden(true) }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Edit event")
    }
}

struct EventEditor: View {
    let event: CoupleEvent?
    let defaultDate: Date
    @Environment(CoupleEventStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var type: CoupleEventType = .date
    @State private var date = Date()
    @State private var yearly = false
    @State private var reminder: ReminderOffset = .none
    @State private var denied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    CouplionTextField(title: "Title", placeholder: "e.g. Dinner at the harbor", text: $title)
                    Picker("Type", selection: $type) {
                        ForEach(CoupleEventType.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    DatePicker("When", selection: $date).appText(.bodyMd).frame(minHeight: 44)
                    if type == .anniversary {
                        Toggle("Repeats every year", isOn: $yearly).appText(.bodyMd).frame(minHeight: 44)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Picker("My reminder", selection: $reminder) {
                            ForEach(ReminderOffset.allCases) { Text($0.displayName).tag($0) }
                        }
                        .frame(minHeight: 44)
                        Text("Reminders are personal. Your partner chooses their own.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        if denied {
                            Text("Notifications are turned off for Couplion. You can enable them in Settings to get reminders. Your event is saved either way.")
                                .appText(.bodySm, color: AppColor.secondary)
                        }
                    }
                    CouplionButton(title: "Save") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if let event {
                        CouplionButton(title: "Delete event", variant: .ghost) { store.delete(event.id); dismiss() }
                    }
                }
                .padding(AppSpacing.margin)
            }
            .background(AmbientBackground())
            .navigationTitle(event == nil ? "New event" : "Edit event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                title = event?.title ?? ""; type = event?.type ?? .date
                date = event?.date ?? defaultDate; yearly = event?.repeatsYearly ?? false
                reminder = event?.myReminder ?? .none
            }
            .onChange(of: reminder) { _, new in
                guard new != .none else { denied = false; return }
                Task { denied = await ReminderScheduler.requestAccess() == .denied }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var e = event ?? CoupleEvent(title: "")
        e.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        e.type = type; e.date = date
        e.repeatsYearly = type == .anniversary && yearly
        e.reminders[.me] = reminder
        store.save(e)
        dismiss()
    }
}

#Preview {
    NavigationStack { SharedCalendarView() }
        .environment(CoupleEventStore())
        .environment(SessionStore())
}
