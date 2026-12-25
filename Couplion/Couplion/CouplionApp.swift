import SwiftUI

@main
struct CouplionApp: App {
    @State private var session = SessionStore()
    @State private var privacySettings = PrivacySettings()
    @State private var entitlement = CoupleEntitlement()
    @State private var bucketList = BucketListStore()
    @State private var dateIdeas = DateIdeasStore()
    @State private var events = CoupleEventStore()
    @State private var loveNotes = LoveNoteStore()
    @State private var capsules = TimeCapsuleStore()
    @State private var moods = MoodStore()
    @State private var questionPacks = QuestionPackStore()
    @State private var dailyQuestion = DailyQuestionStore()
    @State private var savings = SavingsStore()
    @State private var budget = BudgetStore()
    @State private var wishlist = WishlistStore()
    @State private var language = LanguageStore()

    init() { FontRegistrar.registerBundledFonts() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(privacySettings)
                .environment(entitlement)
                .environment(bucketList)
                .environment(dateIdeas)
                .environment(events)
                .environment(loveNotes)
                .environment(capsules)
                .environment(moods)
                .environment(questionPacks)
                .environment(dailyQuestion)
                .environment(savings)
                .environment(budget)
                .environment(wishlist)
                .environment(language)
                .environment(\.locale, language.locale)
                .id(language.selection)
                .tint(AppColor.deepBurgundy)
        }
    }
}
