import Foundation

/// The skills Clappin measures. These are the 8 dimensions on the Profile screen.
enum Skill: String, Codable, CaseIterable {
    case fillers = "Filler words"
    case pace = "Pace"
    case clarity = "Clarity"
    case fluency = "Fluency"
    case grammar = "Grammar"
    case pronunciation = "Pronunciation"
    case vocabulary = "Vocabulary"
    case expression = "Expression"
}

/// What the user wants to get better at. Each goal trains exactly three skills, so every card reads the same
/// and the user can see what picking it changes.
enum GoalID: String, Codable, CaseIterable, Identifiable {
    case lead, pitch, interview, confident, fillers, accuracy, natural, custom
    var id: String { rawValue }

    var label: String {
        switch self {
        case .lead: "Lead meetings"
        case .pitch: "Pitch ideas"
        case .interview: "Ace interviews"
        case .confident: "Sound confident"
        case .fillers: "Drop the fillers"
        case .accuracy: "Fix mistakes"
        case .natural: "Sound natural"
        case .custom: "Something else"
        }
    }

    /// One short line (kept under ~40 characters so every card is two lines at most).
    var sub: String {
        switch self {
        case .lead: "Updates and stand-ups, no rambling"
        case .pitch: "Explain a plan so people say yes"
        case .interview: "Answer clearly under pressure"
        case .confident: "A steady voice on calls"
        case .fillers: "Fewer basically, like and um"
        case .accuracy: "Grammar and words you keep missing"
        case .natural: "Better words, less textbook"
        case .custom: "Tell Clapp in a few words"
        }
    }

    /// The three skills Clapp will watch for this goal, most important first.
    var skills: [Skill] {
        switch self {
        case .lead: [.clarity, .pace, .fillers]
        case .pitch: [.clarity, .expression, .fluency]
        case .interview: [.fillers, .fluency, .grammar]
        case .confident: [.pace, .expression, .pronunciation]
        case .fillers: [.fillers, .fluency, .pace]
        case .accuracy: [.grammar, .pronunciation, .vocabulary]
        case .natural: [.vocabulary, .expression, .fluency]
        case .custom: []
        }
    }

    /// Brand icon (sliced from the brand icon grid).
    var icon: String {
        switch self {
        case .lead: "icon-practice-ai"
        case .pitch: "icon-quick-tip"
        case .interview: "icon-feedback"
        case .confident: "icon-record"
        case .fillers: "icon-filler-words"
        case .accuracy: "icon-grammar"
        case .natural: "icon-improve"
        case .custom: "icon-ai-coach"
        }
    }
}

enum WhereID: String, Codable, CaseIterable, Identifiable {
    case ai, email, calls, interviews, presentations, brainstorming, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .ai: "AI chat"
        case .email: "Email & messages"
        case .calls: "Calls"
        case .interviews: "Interviews"
        case .presentations: "Presentations"
        case .brainstorming: "Brainstorming"
        case .other: "Other"
        }
    }
    var symbol: String {
        switch self {
        case .ai: "bubble.left.and.bubble.right"
        case .email: "envelope"
        case .calls: "phone"
        case .interviews: "person.2"
        case .presentations: "rectangle.on.rectangle"
        case .brainstorming: "lightbulb"
        case .other: "ellipsis"
        }
    }
}

enum FeedbackLanguage: String, Codable, CaseIterable { case english = "English", hinglish = "Hinglish" }
enum SpeakAs: String, Codable, CaseIterable {
    case english = "Mostly English", hinglish = "Hinglish", hindi = "Mostly Hindi"
}

/// The English the user wants to hear when Clappin says a word or sentence out loud.
enum Accent: String, Codable, CaseIterable, Identifiable {
    case indian, american, british
    var id: String { rawValue }

    var label: String {
        switch self {
        case .indian: "Indian"
        case .american: "American"
        case .british: "British"
        }
    }
    var detail: String {
        switch self {
        case .indian: "Clear Indian English. The one most people around you speak."
        case .american: "General American, as in most calls, films and software."
        case .british: "Standard British English."
        }
    }
    /// The voice language.
    var language: String {
        switch self {
        case .indian: "en-IN"
        case .american: "en-US"
        case .british: "en-GB"
        }
    }
    /// Short sentence for the preview button. Chosen for words where the accents really differ.
    var sample: String { "Let's check the schedule for Wednesday." }
}

/// The hold-to-talk shortcut the user picked. `custom` uses `Profile.customShortcut`.
enum ShortcutChoice: String, Codable, CaseIterable, Identifiable {
    case fn, ctrlOptSpace, custom
    var id: String { rawValue }

    /// Older builds saved other values (e.g. "optionSpace"). Fall back to fn instead of failing to load the profile.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = ShortcutChoice(rawValue: raw) ?? .fn
    }

    /// Keys of the two built-in options. Empty for `custom`.
    var keys: [String] {
        switch self {
        case .fn: ["fn"]
        case .ctrlOptSpace: ["⌃", "⌥", "Space"]
        case .custom: []
        }
    }
}

/// A shortcut the user recorded by pressing it.
struct CustomShortcut: Codable, Equatable {
    var keyCode: UInt16
    /// Carbon modifier mask (cmd 256, shift 512, option 2048, control 4096). 0 for a lone modifier key.
    var carbonModifiers: UInt32
    /// Display labels, e.g. ["⌘", "K"], ["F5"] or ["Right ⌘"].
    var keys: [String]
    /// A single modifier key such as Right ⌘. Needs Input Monitoring, like fn.
    var modifierOnly: Bool
}

/// When the user wants their coaching session. Chosen by the user, never fixed by us.
enum SessionTime: String, Codable, CaseIterable, Identifiable {
    case morning, lunch, evening, night
    var id: String { rawValue }

    var label: String {
        switch self {
        case .morning: "Morning"
        case .lunch: "Lunch"
        case .evening: "Evening"
        case .night: "Night"
        }
    }

    var detail: String {
        switch self {
        case .morning: "Start of your day"
        case .lunch: "Midday check-in"
        case .evening: "End of your day"
        case .night: "Before you sleep"
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .lunch: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }

    /// The hour (24h) a reminder would use for this session.
    var hour: Int {
        switch self {
        case .morning: 9
        case .lunch: 13
        case .evening: 19
        case .night: 21
        }
    }
}

/// How much the user talks in a typical day. A starting guess until real numbers arrive.
enum TalkVolume: String, Codable, CaseIterable, Identifiable {
    case light, moderate, heavy
    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: "A little"
        case .moderate: "A fair amount"
        case .heavy: "A lot"
        }
    }

    /// Written as everyday comparisons. A short email is about 100 words.
    var detail: String {
        switch self {
        case .light: "Like 10 short emails, or a short call"
        case .moderate: "Like 10 to 30 emails, or a couple of calls"
        case .heavy: "Like 30+ emails, or long meetings"
        }
    }

    /// Words to speak before the first session opens. Same for everyone, so the first session comes early.
    var unlockWords: Int { SentenceStore.unlockWords }

    /// Midpoint of the day this option describes. Used to work out the daily minimum.
    var typicalDayWords: Int {
        switch self {
        case .light: 500
        case .moderate: 2000
        case .heavy: 3500
        }
    }

    /// Least speech a day needs for a session worth doing: 20% of a typical day, never below 150.
    var dailyMinimumWords: Int { max(150, typicalDayWords / 5) }

    /// How long a session runs for this much talking. Not shown to the user.
    var sessionMinutes: Int {
        switch self {
        case .light: 3
        case .moderate: 5
        case .heavy: 7
        }
    }
}

/// Everything the user told Clapp about themselves. Persisted as JSON in UserDefaults.
struct Profile: Codable, Equatable {
    var name = ""
    var goals: [GoalID] = []            // ranked, max 3
    var customGoal = ""
    var wheres: [WhereID] = []
    var otherWhere = ""
    var feedbackLanguage: FeedbackLanguage = .english
    var speakAs: SpeakAs = .hinglish
    var accent: Accent = .indian        // the voice for "Hear it"
    var shortcut: ShortcutChoice = .fn
    var customShortcut: CustomShortcut?
    var sessionTime: SessionTime? {     // nil until the user picks one
        didSet { if let t = sessionTime { reminderHour = t.hour } }
    }
    var talkVolume: TalkVolume?         // nil until the user answers
    var showPill = true                 // the little wave while the shortcut is held
    var typeIntoApps = true             // paste the cleaned-up words where your cursor is
    var onlineHelp = true               // a new install starts with it on, and onboarding shows the switch. Profiles saved before it existed stay off
    var dictionary: [String] = []       // words and names to always spell this way
    var reminderHour = 19               // 7 pm
    var shortcutTested = false
    var onboarded = false
    var guideHidden = false             // hides the Get started checklist on Today
    var everPassedDrill = false         // a drill was passed at least once, for the checklist

    init() {}
    init(name: String, goals: [GoalID], customGoal: String, wheres: [WhereID], otherWhere: String,
         feedbackLanguage: FeedbackLanguage, speakAs: SpeakAs, reminderHour: Int,
         shortcutTested: Bool, onboarded: Bool) {
        self.name = name; self.goals = goals; self.customGoal = customGoal; self.wheres = wheres
        self.otherWhere = otherWhere; self.feedbackLanguage = feedbackLanguage; self.speakAs = speakAs
        self.reminderHour = reminderHour; self.shortcutTested = shortcutTested; self.onboarded = onboarded
    }

    // Tolerant decoding so profiles saved by older builds still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        goals = try c.decodeIfPresent([GoalID].self, forKey: .goals) ?? []
        customGoal = try c.decodeIfPresent(String.self, forKey: .customGoal) ?? ""
        wheres = try c.decodeIfPresent([WhereID].self, forKey: .wheres) ?? []
        otherWhere = try c.decodeIfPresent(String.self, forKey: .otherWhere) ?? ""
        feedbackLanguage = try c.decodeIfPresent(FeedbackLanguage.self, forKey: .feedbackLanguage) ?? .english
        speakAs = try c.decodeIfPresent(SpeakAs.self, forKey: .speakAs) ?? .hinglish
        accent = (try? c.decodeIfPresent(Accent.self, forKey: .accent)) ?? .indian
        shortcut = (try? c.decodeIfPresent(ShortcutChoice.self, forKey: .shortcut)) ?? .fn
        customShortcut = try? c.decodeIfPresent(CustomShortcut.self, forKey: .customShortcut)
        if shortcut == .custom && customShortcut == nil { shortcut = .fn }
        sessionTime = try? c.decodeIfPresent(SessionTime.self, forKey: .sessionTime)
        talkVolume = try? c.decodeIfPresent(TalkVolume.self, forKey: .talkVolume)
        showPill = (try? c.decodeIfPresent(Bool.self, forKey: .showPill)) ?? true
        typeIntoApps = (try? c.decodeIfPresent(Bool.self, forKey: .typeIntoApps)) ?? true
        onlineHelp = (try? c.decodeIfPresent(Bool.self, forKey: .onlineHelp)) ?? false
        dictionary = (try? c.decodeIfPresent([String].self, forKey: .dictionary)) ?? []
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? 19
        shortcutTested = try c.decodeIfPresent(Bool.self, forKey: .shortcutTested) ?? false
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
        guideHidden = try c.decodeIfPresent(Bool.self, forKey: .guideHidden) ?? false
        everPassedDrill = try c.decodeIfPresent(Bool.self, forKey: .everPassedDrill) ?? false
    }

    // MARK: Session thresholds

    /// Words to speak before the first session opens.
    var unlockWords: Int { talkVolume?.unlockWords ?? SentenceStore.unlockWords }
    /// Least speech a day needs for a session worth doing.
    var dailyMinimumWords: Int { talkVolume?.dailyMinimumWords ?? SentenceStore.minimumSessionWords }

    // MARK: Shortcut helpers

    var shortcutKeys: [String] { shortcut == .custom ? (customShortcut?.keys ?? []) : shortcut.keys }
    /// "fn", "⌃ ⌥ Space", "⌘ K"
    var shortcutSpoken: String { shortcutKeys.joined(separator: " ") }
    var shortcutNeedsPermission: Bool {
        switch shortcut {
        case .fn: true
        case .ctrlOptSpace: false
        case .custom: customShortcut?.modifierOnly ?? false
        }
    }
}
