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

/// Everything the user told Clapp about themselves. Persisted as JSON in UserDefaults.
struct Profile: Codable, Equatable {
    var name = ""
    var goals: [GoalID] = []            // ranked, max 3
    var customGoal = ""
    var wheres: [WhereID] = []
    var otherWhere = ""
    var feedbackLanguage: FeedbackLanguage = .english
    var speakAs: SpeakAs = .hinglish
    var shortcut: ShortcutChoice = .fn
    var customShortcut: CustomShortcut?
    var reminderHour = 19               // 7 pm
    var shortcutTested = false
    var onboarded = false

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
        shortcut = (try? c.decodeIfPresent(ShortcutChoice.self, forKey: .shortcut)) ?? .fn
        customShortcut = try? c.decodeIfPresent(CustomShortcut.self, forKey: .customShortcut)
        if shortcut == .custom && customShortcut == nil { shortcut = .fn }
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? 19
        shortcutTested = try c.decodeIfPresent(Bool.self, forKey: .shortcutTested) ?? false
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
    }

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
