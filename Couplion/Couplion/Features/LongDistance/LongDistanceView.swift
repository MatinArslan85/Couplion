import SwiftUI

/// Two clocks, no location access. Partner time zone is chosen manually.
struct LongDistanceView: View {
    @Environment(SessionStore.self) private var session
    @State private var store = LongDistanceStore()
    @State private var showingPicker = false
    @State private var meetingDate = Date().addingTimeInterval(7 * 86_400)
    @State private var meetingLabel = ""
    private var plans: [WatchPlan] { store.plans }
    @State private var planTitle = ""
    @State private var planDate = Date().addingTimeInterval(86_400)

    private var partnerZone: TimeZone? { session.partnerTimeZoneID.flatMap(TimeZone.init(identifier:)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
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
                                     message: "Shared clocks and plans appear once you and your partner are paired.")
                }
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    clocks(now: ctx.date)
                }
                Button { showingPicker = true } label: {
                    Label(partnerZone == nil ? L("Choose partner's time zone") : L("Change partner's time zone"), systemImage: "globe")
                        .appText(.labelLg, color: AppColor.primaryContainer)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
                }
                .buttonStyle(.plain)
                Text("Chosen by you. Couplion never uses your location.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                if store.isLoading && !store.hasLoaded { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Loading") }
                nextMeeting
                scheduler
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Long distance")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPicker) { ZonePicker(store: store) }
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
    }

    private var nextMeeting: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Next time together").appText(.headlineSm).accessibilityAddTraits(.isHeader)
            CouplionCard(padding: AppSpacing.md) {
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    if let at = store.nextMeetingAt {
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now),
                                                                   to: Calendar.current.startOfDay(for: at)).day ?? 0
                        Text(days > 1 ? L("In %lld days", days) : (days == 1 ? L("In 1 day") : (days == 0 ? L("Today") : L("Passed"))))
                            .appText(.headlineMd)
                        Text([store.nextMeetingLabel, at.appFormatted(time: .shortened)]
                            .compactMap { $0 }.joined(separator: " · "))
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        CouplionButton(title: "Clear", variant: .ghost) { store.setNextMeeting(date: nil, label: nil) }
                    } else {
                        CouplionTextField(title: "What are you counting down to?", placeholder: "e.g. Visit in Lisbon", text: $meetingLabel)
                        DatePicker("When", selection: $meetingDate, in: Date()...).appText(.bodyMd).frame(minHeight: 44)
                        CouplionButton(title: "Set date") { store.setNextMeeting(date: meetingDate, label: meetingLabel) }
                            .disabled(session.coupleID == nil)
                    }
                }
            }
        }
    }

    private func clocks(now: Date) -> some View {
        VStack(spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                clock(name: L("You"), zone: .current, now: now)
                clock(name: session.partnerName ?? L("Partner"), zone: partnerZone, now: now)
            }
            if let z = partnerZone {
                Text(differenceText(z, now: now)).appText(.labelLg, color: AppColor.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func clock(name: String, zone: TimeZone?, now: Date) -> some View {
        CouplionCard(padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name).appText(.labelMd, color: AppColor.onSurfaceVariant)
                if let zone {
                    Text(now.appFormatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone)))
                        .appText(.headlineMd).monospacedDigit()
                    Text(timeOfDay(zone, now: now)).appText(.bodySm, color: AppColor.secondary)
                    Text(zone.identifier.replacingOccurrences(of: "_", with: " ")).appText(.labelSm, color: AppColor.warmGray)
                } else {
                    Text("Not set").appText(.headlineSm, color: AppColor.warmGray)
                    Text("Pick a time zone below").appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func timeOfDay(_ zone: TimeZone, now: Date) -> String {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone
        switch c.component(.hour, from: now) {
        case 5..<12: return L("Morning")
        case 12..<17: return L("Afternoon")
        case 17..<22: return L("Evening")
        default: return L("Night")
        }
    }

    private func differenceText(_ zone: TimeZone, now: Date) -> String {
        let diff = Double(zone.secondsFromGMT(for: now) - TimeZone.current.secondsFromGMT(for: now)) / 3600
        if diff == 0 { return L("Same time zone") }
        if abs(diff) == 1 { return diff > 0 ? L("1 hour ahead of you") : L("1 hour behind you") }
        let n = abs(diff).formatted(.number.precision(.fractionLength(0...1)).locale(Money.locale))
        return diff > 0 ? L("%@ hours ahead of you", n) : L("%@ hours behind you", n)
    }

    private var scheduler: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Watch or listen together").appText(.headlineSm).accessibilityAddTraits(.isHeader)
            CouplionCard(padding: AppSpacing.md) {
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    CouplionTextField(title: "What are you watching or listening to?", placeholder: "e.g. Movie night", text: $planTitle)
                    DatePicker("Start time", selection: $planDate).appText(.bodyMd).frame(minHeight: 44)
                    Text("Shown in your time. Plans are just reminders, there is no media sync.")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    CouplionButton(title: "Add plan") {
                        store.addPlan(title: planTitle, date: planDate)
                        planTitle = ""
                    }
                    .disabled(planTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || session.coupleID == nil)
                }
            }
            ForEach(plans) { p in
                CouplionCard(background: AppColor.surfaceLow, padding: AppSpacing.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.title).appText(.labelLg)
                            Text(planSubtitle(p)).appText(.bodySm, color: AppColor.onSurfaceVariant)
                        }
                        Spacer(minLength: 8)
                        Button { store.deletePlan(p.id) } label: {
                            Image(systemName: "trash").frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Delete plan \(p.title)")
                    }
                }
            }
        }
    }

    private func planSubtitle(_ p: WatchPlan) -> String {
        let mine = p.date.appFormatted(time: .shortened)
        guard let z = partnerZone else { return L("You: %@", mine) }
        return L("You: %@ · Them: %@", mine, p.date.appFormatted(Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: z)))
    }
}

private struct ZonePicker: View {
    let store: LongDistanceStore
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var zones: [String] {
        let all = TimeZone.knownTimeZoneIdentifiers.sorted()
        return query.isEmpty ? all : all.filter { $0.localizedCaseInsensitiveContains(query.replacingOccurrences(of: " ", with: "_")) }
    }

    var body: some View {
        NavigationStack {
            List(zones, id: \.self) { id in
                Button {
                    store.setPartnerZone(id, session: session)
                    dismiss()
                } label: {
                    HStack {
                        Text(id.replacingOccurrences(of: "_", with: " ")).appText(.bodyMd)
                        Spacer()
                        if session.partnerTimeZoneID == id { Image(systemName: "checkmark").foregroundStyle(AppColor.primaryContainer) }
                    }
                    .frame(minHeight: 44)
                }
                .accessibilityAddTraits(session.partnerTimeZoneID == id ? .isSelected : [])
            }
            .searchable(text: $query, prompt: "Search city or region")
            .navigationTitle("Partner's time zone")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

#Preview {
    let s = SessionStore()
    s.partnerTimeZoneID = "Asia/Tokyo"
    s.partnerName = "Alex"
    return NavigationStack { LongDistanceView() }.environment(s)
}
