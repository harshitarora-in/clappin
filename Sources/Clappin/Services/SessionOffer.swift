import Foundation

/// Where today's coaching session stands, remembered on this Mac. It resets each day.
struct SessionProgress: Codable, Equatable {
    var day: String
    /// The user opened the session and got into the drills.
    var started = false
    /// The user reached the summary.
    var finished = false
    /// Drills passed today, by id.
    var passed: Set<String> = []

    static func today() -> SessionProgress { SessionProgress(day: dayKey()) }

    static func dayKey(_ date: Date = .now) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// What the "start" button should say and do, given what the user already did today.
struct SessionOffer: Equatable {
    enum Kind: Equatable {
        /// Nothing done yet today.
        case start
        /// Started, and left before the end.
        case resume
        /// Finished, with some drills not passed.
        case retry
        /// Finished, and everything passed.
        case done
    }

    let kind: Kind
    /// The drills that would run.
    let drills: [Drill]
    let total: Int

    init(drills all: [Drill], progress: SessionProgress) {
        total = all.count
        let left = all.filter { !progress.passed.contains($0.id) }
        if all.isEmpty || !progress.started {
            kind = .start
            drills = all
        } else if left.isEmpty {
            kind = .done
            drills = all
        } else {
            kind = progress.finished ? .retry : .resume
            drills = left
        }
    }

    /// The button.
    var button: String {
        switch kind {
        case .start: "Start today's session"
        case .resume: "Resume session"
        case .retry: drills.count == 1 ? "Retry the one you missed" : "Retry the \(drills.count) you missed"
        case .done: "Go again"
        }
    }

    /// A shorter button for a card that has its own headline.
    var shortButton: String {
        switch kind {
        case .start: "Start session"
        case .resume: "Resume"
        case .retry: "Retry"
        case .done: "Go again"
        }
    }

    /// The card headline.
    var headline: String {
        let minutes = max(2, drills.count * 2)
        switch kind {
        case .start: return "\(drills.count) \(drills.count == 1 ? "thing" : "things") to work on, about \(max(minutes, 7)) minutes"
        case .resume: return "Pick up where you left off"
        case .retry: return "\(drills.count) \(drills.count == 1 ? "thing" : "things") still to get right"
        case .done: return "Today's session is done"
        }
    }

    /// One line under the headline.
    var detail: String {
        let passed = total - (kind == .done ? 0 : drills.count)
        switch kind {
        case .start: return drills.map(\.title).joined(separator: "  \u{00B7}  ")
        case .resume: return "\(passed) of \(total) done. About \(max(2, drills.count * 2)) minutes left."
        case .retry: return "\(passed) of \(total) passed. Go for a score of \(SessionRunner.passMark) or more on the rest."
        case .done: return "All \(total) passed. Go again whenever you want more practice."
        }
    }
}
