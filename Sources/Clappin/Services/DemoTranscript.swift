import Foundation

/// Developer testing: turns a transcript (a file, pasted text, or the built-in sample) into dictation-sized entries,
/// so a session can be tried without speaking 1,000 words first.
enum DemoTranscript {
    /// Longest entry before a long paragraph is cut at sentence ends. Roughly what one hold of the key produces.
    static let maxWordsPerEntry = 32
    /// Entries shorter than this are dropped. They are noise, not speech.
    static let minWordsPerEntry = 3
    /// Speaking pace used to give imported entries a duration, in words a minute.
    static let pace = 150.0

    /// One entry per line. Long lines are cut at sentence ends and regrouped. Bullets, timestamps and blank lines are ignored.
    static func parse(_ text: String) -> [String] {
        var entries: [String] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line = strip(rawLine)
            guard !line.isEmpty else { continue }
            if wordCount(line) <= maxWordsPerEntry {
                entries.append(line)
                continue
            }
            var group = ""
            line.enumerateSubstrings(in: line.startIndex..., options: .bySentences) { sentence, _, _, _ in
                guard let sentence = sentence?.trimmingCharacters(in: .whitespaces), !sentence.isEmpty else { return }
                if !group.isEmpty, wordCount(group) + wordCount(sentence) > maxWordsPerEntry {
                    entries.append(group)
                    group = ""
                }
                group += (group.isEmpty ? "" : " ") + sentence
            }
            if !group.isEmpty { entries.append(group) }
        }
        return entries.filter { wordCount($0) >= minWordsPerEntry }
    }

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    /// Seconds of speech an entry would take at a normal pace.
    static func seconds(for text: String) -> Double {
        Double(wordCount(text)) / pace * 60
    }

    /// Removes list bullets, speaker labels ("Harshit:") and leading timestamps ("[00:12]", "0:12").
    private static func strip(_ line: String) -> String {
        var s = line.trimmingCharacters(in: .whitespaces)
        let patterns = [#"^\s*[-*•]\s+"#, #"^\s*\[?\d{1,2}:\d{2}(:\d{2})?\]?\s*[-–]?\s*"#, #"^\s*[A-Z][A-Za-z ]{0,20}:\s+"#]
        for pattern in patterns {
            if let range = s.range(of: pattern, options: .regularExpression) { s.removeSubrange(range) }
        }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// About 1,100 words of everyday work speech with the slips and fillers Clappin looks for. Plain text, no network.
    static let sample: String = """
    Um, so basically I wanted to give you a quick update on the onboarding project.
    We was supposed to launch last week, but the design team are still waiting for the final copy.
    Actually, I think we should discuss about the timeline again, because there is less people on the team now.
    Uh, Ravi and me is going to review the checklist on Monday, basically to make sure nothing is missing.
    I have a idea for the welcome screen, you know, something simple that shows the three main steps.
    Yesterday I send the draft to Priya, and she said she will revert back by Thursday.
    Um, the numbers is looking good, but I mean, we need more data before we can say anything for sure.
    Basically, the signup rate has went up by twelve percent since we changed the button.
    I am knowing this customer for a long time, and he don't like long forms at all.
    Can you please do the needful and share the report before the call?
    Uh, we have less bugs this month, which is kind of a good sign, actually.
    The team are happy with the new design, but they are worried on the deadline.
    I will prepone the meeting to ten o'clock so that everyone can join.
    Actually, I didn't saw the message from Sandeep until late in the evening.
    You know, the problem is that people enters their email wrong and then they can't login.
    So basically we should add a confirmation step, um, before the account is created.
    She have a lot of experience in design, so I think she is good in explaining things to the team.
    We need to send updates to customers, but there is no one who owns the process right now.
    I mean, it depends of how much time we have, but I would say two weeks is realistic.
    Um, last month we was getting around three hundred signups a day.
    Now we are getting less complaints, which is great, you know, because support was really stretched.
    Basically, I want to discuss about the pricing page in tomorrow's meeting.
    Uh, my manager is out of station till Friday, so I will take the decision myself.
    The informations in the dashboard is not up to date, actually.
    Let me explain you the plan step by step, so that everyone is on the same page.
    Um, first we fix the login issue, then we work on the reminders, and after that we look at the report.
    He explained me the whole process yesterday, and it was kind of confusing, to be honest.
    I have went through the feedback and basically most people want a simpler home screen.
    Uh, there is a lot of positive comments about the voice feature, you know.
    We should not to change too many things at once, because then we can't tell what worked.
    Actually, the budget is fine, but the vendor are asking for more money.
    Please revert back to me by end of day, basically I just need a yes or no.
    Um, the meeting went good and everyone agreed on the next steps.
    I am having a doubt about the schedule, can we check it once more?
    The customer ask us for a demo, so we is preparing something simple for Wednesday.
    Uh, I told to him that we will fix it by this week.
    Basically, there is two options, either we wait or we ship a smaller version now.
    Actually, I prefer the smaller version, because we will learn faster, you know.
    If we have less meetings, the team can focus on the real work.
    Um, the release notes are ready, but the screenshots needs an update.
    I will send you the link after I will finish the review.
    Honestly, I am not sure if the new flow is more better than the old one.
    We got feedback from five users, and they all says the same thing, basically that the first step is too long.
    Uh, can you tell me the status of the invoice? The finance team are asking.
    I mean, she is very good, but she don't have enough time to take more work.
    The project is going on well, and I am confident that we will finish on time.
    Um, tomorrow I will meet the investor and discuss about the roadmap.
    Actually, we should keep the pricing same for the existing users, kind of a loyalty thing.
    Yesterday we discussed about the hiring plan, and the team agreed to start with two designers.
    Basically, a good onboarding is the first step to a good product, you know.
    There was many people in the call, so I could not hear properly.
    Uh, I am waiting for his reply since morning.
    We have less time than I thought, so we need to decide quickly.
    I will call you in the evening, and we can talk about it in details.
    Um, the deck is almost ready, I only need to add a slide on the next steps.
    She gave me a good advice, which was to talk to more users before building anything.
    Actually, I have forgot to attach the file, so I will send it again.
    The data show that people who finish onboarding stay longer, basically twice as long.
    I am particularly excited about the new onboarding flow, and specifically the first screen.
    The schedule for Wednesday is tight, but I think it is comfortable enough for the team.
    She is an entrepreneur, and she wants the product development to be fast.
    We need a clear strategy for the next quarter, because the opportunity is really big.
    The work environment is nice, and the whole team is available all week.
    It is necessary to define the metrics before we start the analysis, because the stakeholder will ask.
    Uh, I usually check the analytics every morning, and the revenue looks probably fine this month.
    Uh, I want to share some thoughts on how we run the weekly review, because it takes more time than it should.
    Basically, everyone gives a long update, and by the end we have less time for the real questions.
    I think we should keep each update under two minutes, you know, and move the details to a document.
    Um, Ravi and Priya has already agreed to try this for a month, so I will set it up from Monday.
    We can see after four weeks whether the meetings are getting shorter and the team feels more clear.
    Actually, there is one more thing I want to check with the support team, about the tickets from last week.
    The customers is asking for the same feature again and again, and I mean, it is not a big change.
    Uh, I will talk with the engineers tomorrow and see how much time it will take.
    Basically, if it is small we do it this sprint, otherwise we plan it for the next one.
    Um, one more update, the new hire have joined yesterday, and she will sit with the design team for the first week.
    I am very excited for her, because she worked on a similar product in her last company.
    Please let me know if you have any questions, and thanks everyone for your time today.
    """
}
