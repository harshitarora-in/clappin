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

/// What the user wants to get better at. Each goal improves a specific set of skills,
/// so picking a goal tells Clapp what to watch for.
enum GoalID: String, Codable, CaseIterable, Identifiable {
    case lead, pitch, interview, confident, fillers, accuracy, natural, custom
    var id: String { rawValue }

    var label: String {
        switch self {
        case .lead: "Lead meetings"
        case .pitch: "Pitch your ideas"
        case .interview: "Ace interviews"
        case .confident: "Sound confident on calls"
        case .fillers: "Drop the fillers"
        case .accuracy: "Fix repeat mistakes"
        case .natural: "Sound more natural"
        case .custom: "Something else"
        }
    }

    /// One line on the situation it helps with.
    var sub: String {
        switch self {
        case .lead: "Updates and stand-ups without rambling"
        case .pitch: "Explain a plan so people say yes"
        case .interview: "Answer clearly under pressure"
        case .confident: "A steady voice with clients and seniors"
        case .fillers: "Fewer \"basically\", \"like\" and \"um\""
        case .accuracy: "Grammar slips and words you keep getting wrong"
        case .natural: "Better words and phrasing, less textbook"
        case .custom: "Tell Clapp in a few words"
        }
    }

    /// The skills Clapp will watch for this goal, in order of importance.
    var skills: [Skill] {
        switch self {
        case .lead: [.clarity, .pace, .fillers]
        case .pitch: [.clarity, .expression, .fluency]
        case .interview: [.fillers, .fluency, .grammar]
        case .confident: [.pace, .expression, .pronunciation]
        case .fillers: [.fillers, .fluency]
        case .accuracy: [.grammar, .pronunciation]
        case .natural: [.vocabulary, .expression]
        case .custom: []
        }
    }

    var symbol: String {
        switch self {
        case .lead: "person.3"
        case .pitch: "lightbulb"
        case .interview: "person.wave.2"
        case .confident: "phone"
        case .fillers: "waveform.path"
        case .accuracy: "checkmark.seal"
        case .natural: "sparkles"
        case .custom: "plus"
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

/// The hold-to-talk shortcut. `fn` needs the Input Monitoring permission; the others work without any.
enum ShortcutChoice: String, Codable, CaseIterable, Identifiable {
    case fn, optionSpace, ctrlOptL
    var id: String { rawValue }

    var keys: [String] {
        switch self {
        case .fn: ["fn"]
        case .optionSpace: ["⌥", "Space"]
        case .ctrlOptL: ["⌃", "⌥", "L"]
        }
    }
    var title: String {
        switch self {
        case .fn: "Hold fn"
        case .optionSpace: "Hold ⌥ Space"
        case .ctrlOptL: "Hold ⌃⌥ L"
        }
    }
    var detail: String {
        switch self {
        case .fn: "Needs the Shortcut permission"
        case .optionSpace, .ctrlOptL: "Works without any permission"
        }
    }
    var needsPermission: Bool { self == .fn }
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
        shortcut = try c.decodeIfPresent(ShortcutChoice.self, forKey: .shortcut) ?? .fn
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? 19
        shortcutTested = try c.decodeIfPresent(Bool.self, forKey: .shortcutTested) ?? false
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
    }
}
