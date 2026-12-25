import Foundation

/// Truth or Dare content + deck logic. Static, on-device data (nothing is sent or stored).
/// Strings are kept in this catalog so they can be moved to a String Catalog later.
/// Premium split (owner decision): Sweet & Simple free; Flirty and Spicy 18+ premium (couple-level, ADR-007).
/// Known limit: gating is client-side because the content ships in the app.

enum TODKind: String, Sendable { case truth, dare }

enum TODCategory: String, CaseIterable, Identifiable, Sendable {
    case sweet, flirty, spicy
    var id: String { rawValue }
    var title: String {
        switch self { case .sweet: L("Sweet & Simple"); case .flirty: L("Flirty"); case .spicy: L("Spicy 18+") }
    }
    var blurb: String {
        switch self {
        case .sweet: L("Warm, light and easy to start with.")
        case .flirty: L("Playful, romantic and a little cheeky.")
        case .spicy: L("Sensual and intimate, for adults who both want to play.")
        }
    }
    var systemImage: String {
        switch self { case .sweet: "heart"; case .flirty: "sparkles"; case .spicy: "flame" }
    }
    var isPremium: Bool { self != .sweet }
    var requiresAdultOptIn: Bool { self == .spicy }
}

struct TODPrompt: Identifiable, Hashable, Sendable {
    let id: String
    let kind: TODKind
    let text: String
    /// Doable over a video call / while apart.
    let remoteFriendly: Bool
}

/// Shuffled deck: no prompt repeats until every prompt has been drawn, then it reshuffles
/// (never putting the last-drawn prompt first).
struct TODDeck<RNG: RandomNumberGenerator> {
    private(set) var pool: [TODPrompt]
    private var queue: [TODPrompt] = []
    private var last: TODPrompt?
    private var rng: RNG

    init(pool: [TODPrompt], rng: RNG) {
        self.pool = pool
        self.rng = rng
    }

    mutating func draw() -> TODPrompt? {
        guard !pool.isEmpty else { return nil }
        if queue.isEmpty {
            queue = pool.shuffled(using: &rng)
            if pool.count > 1, queue.last == last { queue.swapAt(0, queue.count - 1) }
        }
        let next = queue.removeLast()
        last = next
        return next
    }
}

enum TODCatalog {
    private static func t(_ c: String, _ i: Int, _ s: String) -> TODPrompt { .init(id: "\(c)-t\(i)", kind: .truth, text: s, remoteFriendly: true) }
    private static func make(_ c: String, truths: [String], dares: [(String, Bool)]) -> [TODPrompt] {
        truths.enumerated().map { t(c, $0.offset + 1, $0.element) }
        + dares.enumerated().map { TODPrompt(id: "\(c)-d\($0.offset + 1)", kind: .dare, text: $0.element.0, remoteFriendly: $0.element.1) }
    }

    static func prompts(for category: TODCategory) -> [TODPrompt] {
        switch category { case .sweet: sweet; case .flirty: flirty; case .spicy: spicy }
    }

    static func pool(_ category: TODCategory, kind: TODKind?, remoteOnly: Bool) -> [TODPrompt] {
        prompts(for: category).filter { p in
            (kind == nil || p.kind == kind) && (!remoteOnly || p.remoteFriendly)
        }
    }

    // MARK: Sweet & Simple (free)
    static var sweet: [TODPrompt] { make("sweet", truths: [
        L("What is a small moment with me that you replay in your head?"),
        L("What is your favourite memory from our first month together?"),
        L("What is something I do that always makes you smile?"),
        L("What was the first thing you noticed about me?"),
        L("Which tiny habit of mine do you secretly love?"),
        L("When did you first feel completely safe with me?"),
        L("Which song reminds you of us?"),
        L("Where would you love to travel with me one day?"),
        L("What is your favourite way to spend a lazy day with me?"),
        L("What is something you are proud of us for?"),
        L("What would you cook or order for our perfect evening?"),
        L("What is a worry that feels lighter since we met?"),
        L("What is one thing you would like us to do more often?"),
        L("What did you think the first time we met?"),
        L("What is the kindest thing a stranger ever did for you?"),
        L("What childhood memory would you love to share with me?"),
        L("What small thing did I do recently that meant a lot to you?"),
        L("Which of my friends or family do you enjoy most, and why?"),
        L("Which nickname of ours do you like best?"),
        L("What is a goal you would love my support with this year?"),
        L("What would your perfect weekend with me look like?"),
        L("What is a skill you wish you had, and how could I help?"),
        L("What do you admire about how I handle hard days?"),
        L("Which film or show would you happily rewatch with me?"),
        L("What is the most thoughtful gift you have ever received?"),
        L("Which of our inside jokes makes you laugh the most?"),
        L("What do you hope we are doing five years from now?"),
        L("What comfort do you need most on a bad day?"),
        L("Is there something you have been meaning to tell me?"),
        L("What tradition would you like us to start?")
    ], dares: [
        (L("Say three things you love about your partner in ten seconds."), true),
        (L("Do your best impression of your partner."), true),
        (L("Sing the chorus of a song that reminds you of us."), true),
        (L("Draw your partner in 30 seconds, then show the result."), true),
        (L("Give your partner a sincere compliment about something you rarely mention."), true),
        (L("Share the last photo of the two of you and tell its story."), true),
        (L("Make your partner laugh without saying a word."), true),
        (L("Dance for 20 seconds to a song your partner picks."), true),
        (L("Write a two-line poem about your partner and read it aloud."), true),
        (L("Give your partner a gentle 30-second shoulder massage."), false),
        (L("Hold hands and take three slow breaths together."), false),
        (L("Invent a silly handshake that belongs only to the two of you."), true),
        (L("Show your partner the funniest thing in your camera roll."), true),
        (L("Fetch your partner a small snack or a glass of water."), false),
        (L("Tell a happy memory of yours in a movie-trailer voice."), true),
        (L("Plan a mini-date for this week and name a day."), true),
        (L("Pull your funniest face and hold it for five seconds."), true),
        (L("Give your partner a hug that lasts a full ten seconds."), false),
        (L("Thank your partner for something specific from this week."), true),
        (L("Teach your partner a word or phrase in a language you know."), true),
        (L("Act out an animal for ten seconds and let your partner guess."), true),
        (L("Fetch something that reminds you of your partner and explain why."), true),
        (L("Hide a little love note where only your partner will find it."), false),
        (L("Take a matching silly selfie and keep a copy each."), true),
        (L("Let your partner give you a nickname for the rest of the day."), true),
        (L("Whisper a sweet compliment in your partner's ear."), false),
        (L("Play best-of-three rock, paper, scissors."), true),
        (L("Give your partner a soft kiss on the forehead."), false),
        (L("Describe your partner to an imaginary stranger in one minute."), true),
        (L("Stand up and stretch together for one minute."), true)
    ]) }

    // MARK: Flirty (premium)
    static var flirty: [TODPrompt] { make("flirty", truths: [
        L("What was the first thing that attracted you to me?"),
        L("When did you realise you were falling for me?"),
        L("Which outfit of mine do you secretly love most?"),
        L("What do you love about the way I look at you?"),
        L("Describe our best kiss so far."),
        L("What is the most romantic thing you have imagined us doing?"),
        L("Which compliment from me do you still think about?"),
        L("When do you feel most attracted to me?"),
        L("What does your perfect date night in with me look like?"),
        L("What do you find irresistible about my voice or my laugh?"),
        L("What flirty message have you wanted to send me?"),
        L("Honestly, what was your first impression of me?"),
        L("What do I do that gives you butterflies?"),
        L("If we had one night in any city, where would it be?"),
        L("What is the most charming thing I have done without realising?"),
        L("At what time of day do you miss me most?"),
        L("What is your favourite way for me to say good morning?"),
        L("Which scent reminds you of me?"),
        L("What would you wear if I took you somewhere fancy?"),
        L("Which of our dates would you relive first?"),
        L("What do you think my best quality is, beyond looks?"),
        L("What is the boldest thing you would do to impress me?"),
        L("What do you love most about being cuddled by me?"),
        L("Have you ever dreamed about us? Tell me about it."),
        L("What would you like me to flirt with you about more often?"),
        L("Which song would you choose for a slow dance with me?"),
        L("When did you first want to kiss me?"),
        L("Which little gesture makes you feel most wanted?"),
        L("What attractive thing about me might surprise me?"),
        L("What romantic surprise would you love from me?")
    ], dares: [
        (L("Deliver your most charming pick-up line with a straight face."), true),
        (L("Hold a slow, lingering look at your partner for ten seconds."), true),
        (L("Blow your partner a kiss in the most dramatic way you can."), true),
        (L("Describe your partner's smile as if it were a love poem."), true),
        (L("Whisper something sweet that only your partner can hear."), false),
        (L("Kiss your partner's hand like a true romantic."), false),
        (L("Pick a song and slow dance for one verse."), true),
        (L("Give your partner a 20-second neck-and-shoulder rub."), false),
        (L("Tell your partner three things you find attractive about them."), true),
        (L("Wink at your partner, then say what you are thinking."), true),
        (L("Strike your best model pose and let your partner rate it."), true),
        (L("Recreate a moment from your first date."), true),
        (L("Feed your partner a bite of something sweet."), false),
        (L("Send your partner a message that says what you are feeling right now."), true),
        (L("Trace a little heart on your partner's palm."), false),
        (L("Give a compliment in your smoothest movie-star voice."), true),
        (L("Tell your partner what you would order for a romantic dinner for two."), true),
        (L("Hold your partner's gaze and say: I am so glad you are mine."), true),
        (L("Give your partner a sweet kiss on the cheek or the wrist."), false),
        (L("Sing one line of a love song straight to your partner."), true),
        (L("Describe the date you would plan if money were no object."), true),
        (L("Take a flirty selfie and send it only to your partner."), true),
        (L("Let your partner choose a sweet nickname and use it all evening."), true),
        (L("Play with your partner's hair for a minute."), false),
        (L("Give your partner a long, slow hug and sway together."), false),
        (L("Narrate your partner like a romance-film hero for 30 seconds."), true),
        (L("Do a playful strut across the room for your partner."), true),
        (L("Whisper: guess what I am thinking, then say something sweet."), false),
        (L("Finish this: You make me feel ___ when you ___."), true),
        (L("Plan a small surprise for your partner and drop one hint now."), true)
    ]) }

    // MARK: Spicy 18+ (premium, adults who both want to play; sensual, never explicit)
    static var spicy: [TODPrompt] { make("spicy", truths: [
        L("What kind of touch from me makes you melt?"),
        L("When did you last feel really drawn to me?"),
        L("Where do you most like to be kissed?"),
        L("What would make an evening with me feel deliciously romantic?"),
        L("What would you like us to take more time over together?"),
        L("What do you love most about how close we get?"),
        L("What is the most attractive thing I have ever said to you?"),
        L("What mood or setting makes you feel most connected to me?"),
        L("How could I make you feel even more desired?"),
        L("What is your favourite memory of us being close?"),
        L("What would you love me to whisper to you?"),
        L("What do you find most alluring about my style?"),
        L("What helps you relax and feel at ease with me?"),
        L("When have you felt most confident in my arms?"),
        L("What kind of night in would you love to plan with me?"),
        L("Which scent, song or light sets a sensual mood for you?"),
        L("What is something new that feels comfortable for us both?"),
        L("When do you feel most playful with me?"),
        L("Which words from me make you feel most desired?"),
        L("What do you love most about the way we kiss?"),
        L("What did you notice about me when you first felt that spark?"),
        L("How do you like to be woken up by me?"),
        L("What would a slow, lazy morning together look like?"),
        L("What do you imagine when you picture a quiet trip for two?"),
        L("What do I do that makes your heart race?"),
        L("Which compliment about yourself would you love to hear more often?"),
        L("What helps you feel safe enough to be playful with me?"),
        L("What is one question you would like me to ask you more often?"),
        L("What would your perfect massage evening look like?"),
        L("What would you love to hear me say when we are close?")
    ], dares: [
        (L("Slowly tell your partner what you find most attractive about them."), true),
        (L("Give your partner a slow, warm kiss, if they would like one."), false),
        (L("Whisper something flirty and wait for their reaction."), false),
        (L("Give a 60-second hand or shoulder massage, if welcome."), false),
        (L("Describe your ideal slow dance in a low, velvety voice."), true),
        (L("Trace your fingertips lightly along your partner's arm, if they are happy with it."), false),
        (L("Put on a song and sway together, close."), false),
        (L("Send a voice note in your softest voice saying what you miss."), true),
        (L("Kiss your partner's neck softly, only if they like."), false),
        (L("Tell your partner in three tasteful sentences about your perfect night in."), true),
        (L("Hold eye contact for 30 seconds without speaking."), true),
        (L("Put on something you feel great in and show your partner."), true),
        (L("Tell your partner how their touch makes you feel."), true),
        (L("Offer your partner a candle-lit foot rub."), false),
        (L("Plan a romantic evening and share one detail you would include."), true),
        (L("Pull your partner close and breathe together for a minute."), false),
        (L("Say what you love most about your partner's eyes, lips or hands."), true),
        (L("Share one thing you would love to do slowly together."), true),
        (L("Kiss each of your partner's fingertips, if welcome."), false),
        (L("Run a hand through your partner's hair while sharing a favourite memory."), false),
        (L("Tell your partner softly how much you desire them."), true),
        (L("Give a long, lingering hug and let your partner be the one to let go."), false),
        (L("Describe your favourite kiss with your partner."), true),
        (L("Place a hand over your partner's heart and say what you feel."), false),
        (L("Send a flirty, tasteful message you would usually keep to yourself."), true),
        (L("Let your partner choose where you give a gentle kiss, anywhere they are comfortable."), false),
        (L("Dim the lights or light a candle and set the mood together."), true),
        (L("Say what you would like tonight in one sentence, then ask if they would too."), true),
        (L("Give your partner a gentle back scratch for one minute."), false),
        (L("Pay your partner a flirty compliment in another language or accent."), true)
    ]) }
}

#if STANDALONE_CHECK
/// Shim so this file compiles standalone (swiftc -D STANDALONE_CHECK); the app target uses the real L().
func L(_ key: String, _ args: CVarArg...) -> String { key }
#endif
