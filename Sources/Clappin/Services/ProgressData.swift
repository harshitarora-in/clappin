import Foundation

/// One day of speech, for the charts on Progress. Worked out from the saved sentences only.
struct DayPoint: Identifiable, Equatable {
    let day: Date
    let words: Int
    let fillers: Int
    /// Words a minute, or nil when too little of the day was timed to say.
    let pace: Int?

    var id: Date { day }
    /// Fillers per 100 words, or nil on a day with no words (and too few to be fair).
    var per100: Double? { words >= 20 ? Double(fillers) / Double(words) * 100 : nil }
}

enum ProgressData {
    /// The last `count` days, oldest first, including days with no speech.
    static func days(_ items: [Sentence], count: Int = 14, now: Date = .now) -> [DayPoint] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.at) }
        return (0..<count).reversed().compactMap { offset -> DayPoint? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let list = grouped[day] ?? []
            let timed = list.filter { ($0.seconds ?? 0) >= 3 }
            let seconds = timed.reduce(0) { $0 + ($1.seconds ?? 0) }
            let timedWords = timed.reduce(0) { $0 + $1.words }
            let pace = seconds >= 10 ? Int((Double(timedWords) / (seconds / 60)).rounded()) : nil
            return DayPoint(day: day,
                            words: list.reduce(0) { $0 + $1.words },
                            fillers: list.reduce(0) { $0 + $1.fillers.count },
                            pace: pace)
        }
    }
}
