import SwiftUI

struct HomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(DailyQuestionStore.self) private var daily
    @State private var model: HomeViewModel
    @State private var showingPacks = false
    @State private var showingAnswer = false
    @State private var showingHistory = false

    init(model: HomeViewModel = HomeViewModel()) { _model = State(initialValue: model) }

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    header
                    switch model.state {
                    case .loading:
                        ProgressView().frame(maxWidth: .infinity, minHeight: 240).accessibilityLabel("Loading")
                    case .failed(let message):
                        StateMessageView(systemImage: "exclamationmark.triangle", title: "Couldn’t load your space", message: LocalizedStringKey(message), actionTitle: "Try again") {
                            model.state = .loading
                            Task { await model.load(partnerName: session.partnerName, startDate: session.relationshipStartDate) }
                        }
                    case .loaded(let snap):
                        content(snap)
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.vertical, AppSpacing.md)
            }
            .scrollIndicators(.hidden)
        }
        .task(id: session.partnerName) { await model.load(partnerName: session.partnerName, startDate: session.relationshipStartDate) }
        .task(id: session.coupleID) { await daily.load(session: session); model.setQuestion(daily.today) }
        .refreshable { await daily.load(session: session); model.setQuestion(daily.today) }
        .onChange(of: daily.today) { _, q in model.setQuestion(q) }
        .sheet(isPresented: $showingPacks) { NavigationStack { QuestionPacksView() } }
        .sheet(isPresented: $showingAnswer) { DailyAnswerSheet() }
        .sheet(isPresented: $showingHistory) { NavigationStack { DailyHistoryView() } }
    }

    // MARK: Sections

    private var header: some View {
        HStack {
            CouplionWordmark()
            Spacer()
            Button {
                // TODO(backend): notifications center
            } label: {
                Image(systemName: "bell").foregroundStyle(AppColor.deepBurgundy).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Notifications")
        }
    }

    @ViewBuilder
    private func content(_ snap: HomeSnapshot) -> some View {
        let name = session.displayName.isEmpty ? nil : session.displayName
        VStack(alignment: .leading, spacing: 4) {
            Text(name.map { L("%@, %@", HomeViewModel.greeting(), $0) } ?? HomeViewModel.greeting())
                .appText(.headlineLg)
            Text(snap.partnerName.map { L("You & %@", $0) } ?? L("Your private space is ready"))
                .appText(.bodyMd, color: AppColor.onSurfaceVariant)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)

        if let partner = snap.partnerName {
            counterCard(snap)
            if let q = snap.question { questionCard(q, partner: partner) }
            else if daily.isLoading && !daily.hasLoaded { ProgressView().frame(maxWidth: .infinity, minHeight: 80).accessibilityLabel("Loading today’s question") }
            else if let message = daily.errorMessage, !daily.hasLoaded {
                StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn’t load today’s question", message: LocalizedStringKey(message), actionTitle: "Try again") {
                    Task { await daily.load(session: session); model.setQuestion(daily.today) }
                }
            }
            MoodCard()
            quickActions
            if let m = snap.milestone { milestoneCard(m) }
            recentMoments(snap.recent)
        } else {
            unpairedCard
        }
    }

    private func counterCard(_ snap: HomeSnapshot) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Label("Together for", systemImage: "heart.fill")
                .appText(.labelMd, color: AppColor.onPrimaryContainer)
            if let start = snap.startDate {
                let days = model.daysTogether(from: start)
                Text("\(days) days").appText(AppTextStyle(size: 40, weight: .semibold, lineHeight: 48, tracking: -0.02, relativeTo: .largeTitle), color: .white)
                Text("Since \(start.formatted(.dateTime.month(.wide).day().year()))")
                    .appText(.bodySm, color: AppColor.onPrimaryContainer)
            } else {
                Text("Add your start date").appText(.headlineMd, color: .white)
                Text("Set it together to start counting days.").appText(.bodySm, color: AppColor.onPrimaryContainer)
            }
        }
        .padding(AppSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [AppColor.primary, AppColor.primaryContainer], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .shadowLevel3()
        .accessibilityElement(children: .combine)
    }

    private func questionCard(_ q: HomeDailyQuestion, partner: String) -> some View {
        CouplionCard(elevated: true) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                HStack {
                    Label("Today’s Question · \(q.hoursLeft) hrs left", systemImage: "clock")
                        .appText(.labelMd, color: AppColor.secondary)
                    Spacer()
                    Text("#\(q.number)").appText(.labelMd, color: AppColor.warmGray)
                }
                if let pack = q.packTitle { Text(pack).appText(.labelMd, color: AppColor.warmGray) }
                Text("“\(q.text)”").appText(.headlineSm)

                if let answer = q.visiblePartnerAnswer {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(partner) answered").appText(.labelMd, color: AppColor.secondary)
                        Text(answer).appText(.bodyMd)
                    }
                    .padding(AppSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                } else {
                    Label(statusText(q, partner: partner), systemImage: q.partnerAnswered ? "lock.fill" : "hourglass")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }

                if let mine = q.myAnswerText {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your answer").appText(.labelMd, color: AppColor.secondary)
                        Text(mine).appText(.bodyMd)
                    }
                }
                if !q.userAnswered {
                    CouplionButton(title: "Answer Together", systemImage: "square.and.pencil") { showingAnswer = true }
                } else if !q.isRevealed {
                    CouplionButton(title: "Edit my answer", variant: .secondary, systemImage: "pencil", height: 44) { showingAnswer = true }
                }
                CouplionButton(title: "Past questions", variant: .ghost, systemImage: "clock.arrow.circlepath", height: 44, expand: false) { showingHistory = true }
                CouplionButton(title: "Question packs", variant: .ghost, systemImage: "rectangle.stack", height: 44, expand: false) { showingPacks = true }
            }
        }
    }

    private func statusText(_ q: HomeDailyQuestion, partner: String) -> String {
        switch (q.userAnswered, q.partnerAnswered) {
        case (false, true): L("%@ has answered. Answer to reveal their response.", partner)
        case (false, false): L("Answers stay hidden until you both answer.")
        case (true, false): L("Waiting for %@. Answers reveal once you both answer.", partner)
        case (true, true): ""
        }
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Quick actions").appText(.headlineSm).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: AppSpacing.md)], spacing: AppSpacing.md) {
                quickAction(L("Send a Poke"), L("Gentle heartbeat ping"), "hand.tap")
                quickAction(L("Add Memory"), L("Photos & notes"), "book")
                quickAction(L("Anniversaries"), L("Shared timeline"), "calendar")
            }
        }
    }

    private func quickAction(_ title: String, _ subtitle: String, _ icon: String) -> some View {
        Button {
            // TODO(backend): route to feature
        } label: {
            CouplionCard(padding: AppSpacing.md) {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: icon).foregroundStyle(AppColor.deepBurgundy).accessibilityHidden(true)
                    Text(title).appText(.labelLg)
                    Text(subtitle).appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                .frame(minHeight: 44, alignment: .topLeading)
            }
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityElement(children: .combine)
    }

    private func milestoneCard(_ m: HomeMilestone) -> some View {
        CouplionCard {
            HStack(spacing: AppSpacing.md) {
                VStack(spacing: 0) {
                    Text(m.month.uppercased()).appText(.labelSm, color: AppColor.secondary)
                    Text(m.day).appText(.headlineMd, color: AppColor.deepBurgundy)
                }
                .frame(width: 56, height: 56)
                .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(m.daysLeft) days left").appText(.labelMd, color: AppColor.secondary)
                    Text(m.title).appText(.labelLg)
                    Text(m.subtitle).appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func recentMoments(_ items: [HomeActivity]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Recent Moments").appText(.headlineSm).accessibilityAddTraits(.isHeader)
            if items.isEmpty {
                Text("Moments you share will appear here.").appText(.bodyMd, color: AppColor.onSurfaceVariant)
            }
            ForEach(items) { item in
                CouplionCard(padding: AppSpacing.md) {
                    HStack(spacing: AppSpacing.md) {
                        Image(systemName: item.systemImage).foregroundStyle(AppColor.secondary).frame(width: 32).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).appText(.labelLg)
                            Text(item.detail).appText(.bodySm, color: AppColor.onSurfaceVariant)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var unpairedCard: some View {
        CouplionCard(elevated: true) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                CouplionMark(size: 44)
                Text("Invite your partner").appText(.headlineMd)
                Text("Your space is private to two people. Invite your partner to start sharing daily questions, memories and dates.")
                    .appText(.bodyMd, color: AppColor.onSurfaceVariant)
                CouplionButton(title: "Invite Partner", systemImage: "person.badge.plus") { session.go(.invitePartner) }
            }
        }
    }
}

#Preview("Paired") {
    HomeView(model: HomeViewModel(state: .loaded(.sample))).environment(SessionStore()).environment(DailyQuestionStore()).environment(QuestionPackStore()).environment(CoupleEntitlement()).environment(MoodStore()).environment(PrivacySettings())
}
#Preview("Unpaired") {
    HomeView(model: HomeViewModel(state: .loaded(.unpaired))).environment(SessionStore()).environment(DailyQuestionStore()).environment(QuestionPackStore()).environment(CoupleEntitlement()).environment(MoodStore()).environment(PrivacySettings())
}
#Preview("Error") {
    HomeView(model: HomeViewModel(state: .failed("Check your connection and try again."))).environment(SessionStore()).environment(DailyQuestionStore()).environment(QuestionPackStore()).environment(CoupleEntitlement()).environment(MoodStore()).environment(PrivacySettings())
}
