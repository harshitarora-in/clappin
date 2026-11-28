import Foundation

/// What a drill teaches before and after the practice: the rule, why it goes wrong, a way to remember it, and examples.
struct Lesson: Codable, Equatable {
    struct Example: Codable, Equatable {
        let wrong: String
        let right: String
    }

    /// The idea in one or two plain sentences.
    var rule: String
    /// Why people slip here, so it stops feeling random.
    var why: String
    /// A short test or habit to use while speaking.
    var trick: String
    /// Wrong and right, in sentences that are not the user's own.
    var examples: [Example]
    /// Fresh sentences to say out loud for the same rule.
    var practice: [String]
}

/// Lessons written by hand for the slips that come up most. Anything else is written by the model and saved on this Mac.
enum LessonLibrary {
    static func curated(_ key: String) -> Lesson? { lessons[key] }

    private static let lessons: [String: Lesson] = [
        "fewer-less": Lesson(
            rule: "Use \u{201C}fewer\u{201D} for things you can count one by one, like people, bugs or meetings. Use \u{201C}less\u{201D} for amounts you can't count, like time, money or noise.",
            why: "In daily talk \u{201C}less\u{201D} is used for both, so it sounds fine. At work and in writing, \u{201C}fewer\u{201D} is the word people expect for anything countable.",
            trick: "Put a number in front. \u{201C}Three bugs\u{201D} works, so say \u{201C}fewer bugs\u{201D}. \u{201C}Three time\u{201D} doesn't, so say \u{201C}less time\u{201D}.",
            examples: [
                .init(wrong: "There are less people today.", right: "There are fewer people today."),
                .init(wrong: "I have less meetings this week.", right: "I have fewer meetings this week."),
                .init(wrong: "We need fewer time to finish.", right: "We need less time to finish.")
            ],
            practice: ["We have fewer bugs than last month.", "There are fewer people in the meeting today.", "I want fewer meetings and less noise."]),

        "agreement": Lesson(
            rule: "The verb has to match the subject. One person or thing takes \u{201C}is, was, has, does\u{201D}. More than one takes \u{201C}are, were, have, do\u{201D}. \u{201C}He\u{201D} and \u{201C}she\u{201D} take \u{201C}doesn't\u{201D}, never \u{201C}don't\u{201D}.",
            why: "A word right before the verb can pull your ear away from the real subject. And \u{201C}Ravi and me\u{201D} is two people, so it needs \u{201C}are\u{201D}, even though it feels like one group.",
            trick: "Find the subject first and cover everything else. \u{201C}Ravi and I\u{201D} is two people, so \u{201C}are\u{201D}. \u{201C}He\u{201D} is one, so \u{201C}doesn't\u{201D}.",
            examples: [
                .init(wrong: "Ravi and me is handling it.", right: "Ravi and I are handling it."),
                .init(wrong: "He don't like long forms.", right: "He doesn't like long forms."),
                .init(wrong: "The numbers is looking good.", right: "The numbers are looking good.")
            ],
            practice: ["Ravi and I are reviewing the plan.", "She doesn't have time this week.", "The numbers are looking good."]),

        "articles": Lesson(
            rule: "Use \u{201C}a\u{201D} or \u{201C}an\u{201D} for one of something that isn't specific yet. Use \u{201C}the\u{201D} for something you both already know. Pick \u{201C}an\u{201D} when the next word starts with a vowel sound.",
            why: "Hindi and many Indian languages don't use articles, so they are easy to drop or swap when you speak English.",
            trick: "First time you mention it: \u{201C}a\u{201D}. Second time: \u{201C}the\u{201D}. \u{201C}I have an idea. The idea is simple.\u{201D} Say \u{201C}an\u{201D} before a vowel sound: an idea, an hour.",
            examples: [
                .init(wrong: "I have a idea.", right: "I have an idea."),
                .init(wrong: "I will talk to manager.", right: "I will talk to the manager."),
                .init(wrong: "She is engineer.", right: "She is an engineer.")
            ],
            practice: ["I have an idea for the welcome screen.", "Please send me the report after the call.", "She is an engineer on the design team."]),

        "tense": Lesson(
            rule: "Use the simple past for something finished at a known time: \u{201C}Yesterday I sent it.\u{201D} Use \u{201C}have\u{201D} plus the past participle when it connects to now: \u{201C}I have finished.\u{201D} Words like \u{201C}know\u{201D} and \u{201C}like\u{201D} don't take \u{201C}-ing\u{201D}.",
            why: "\u{201C}Send, sent\u{201D} and \u{201C}went, gone\u{201D} are easy to mix up when speaking quickly, and \u{201C}I am knowing\u{201D} copies the pattern of \u{201C}I am going\u{201D}.",
            trick: "Yesterday, last week or \u{201C}ago\u{201D} means past tense. After \u{201C}have\u{201D}, use \u{201C}gone\u{201D}, not \u{201C}went\u{201D}.",
            examples: [
                .init(wrong: "Yesterday I send the draft.", right: "Yesterday I sent the draft."),
                .init(wrong: "I have went through the feedback.", right: "I have gone through the feedback."),
                .init(wrong: "I am knowing him for years.", right: "I have known him for years.")
            ],
            practice: ["Yesterday I sent the draft to Priya.", "I have gone through all the feedback.", "I have known him for years."]),

        "prepositions": Lesson(
            rule: "Many verbs and adjectives go with one fixed small word, and some take none. \u{201C}Discuss\u{201D} takes none: \u{201C}discuss the plan\u{201D}. Others: good at, worried about, depends on.",
            why: "Other languages put these words in different places, so \u{201C}discuss about\u{201D} comes from translating word for word.",
            trick: "Learn each verb with its small word as one chunk: \u{201C}depends on\u{201D}, \u{201C}good at\u{201D}, \u{201C}worried about\u{201D}, and \u{201C}discuss\u{201D} on its own.",
            examples: [
                .init(wrong: "Let's discuss about the plan.", right: "Let's discuss the plan."),
                .init(wrong: "She is good in design.", right: "She is good at design."),
                .init(wrong: "It depends of the time.", right: "It depends on the time.")
            ],
            practice: ["Let's discuss the pricing tomorrow.", "She is good at explaining things.", "It depends on how much time we have."])
    ]

    /// The same lesson for any filler word. Fillers are about habit, not grammar.
    static func filler(_ word: String) -> Lesson {
        Lesson(
            rule: "A filler is a word or sound you say while you think. A few are normal. Many make you sound less sure than you are.",
            why: "Silence feels long when you are the one speaking, so your brain fills it. Listeners hear a short pause as someone thinking, not as something missing.",
            trick: "Swap \u{201C}\(word)\u{201D} for a silent breath. Stop, think, then say the next word. Start small: aim for one fewer a minute.",
            examples: [
                .init(wrong: "So basically, the numbers look good.", right: "The numbers look good."),
                .init(wrong: "It's, um, due on Friday.", right: "It's due on Friday.")
            ],
            practice: [])
    }
}
