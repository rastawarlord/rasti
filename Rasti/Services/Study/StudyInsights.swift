//
//  StudyInsights.swift
//  Rasti
//
//  Pure calculations behind the Summary charts: streak, right vs wrong, reviews
//  per day, time of day, study time per day and per deck, and accuracy per deck.
//  Reads ReviewLog values only; writes nothing.
//
//  Definitions:
//  - Right = Hard, Good or Easy (any answer except Again), the same rule the
//    app uses for retention. Wrong = Again.
//  - Study time = the sum of each answer's time (answerDurationSeconds), with
//    each answer capped at 2 minutes so a phone left idle on a card does not
//    count as study. It is an estimate, not a stopwatch.
//  - A study day starts at the user's dayStartHour, as elsewhere in the app.
//

import Foundation

struct DayCount: Equatable, Identifiable, Sendable {
    var day: Date
    var reviews: Int
    var studySeconds: Double
    var id: Date { day }
}

struct DeckAccuracy: Equatable, Identifiable, Sendable {
    var deckID: UUID?
    var deckName: String
    var total: Int
    var right: Int
    var studySeconds: Double
    var id: String { deckID?.uuidString ?? deckName }
    var rate: Double { total == 0 ? 0 : Double(right) / Double(total) }
}

struct OutcomeSplit: Equatable, Sendable {
    var right: Int
    var wrong: Int
    var total: Int { right + wrong }
}

enum StudyInsights {
    /// Longest an answer can count toward study time.
    static let maxSecondsPerAnswer: Double = 120
    /// Minimum answers before a deck is ranked as weak.
    static let minAnswersToRank = 10

    static func outcome(_ logs: [ReviewLog]) -> OutcomeSplit {
        let right = logs.filter { $0.rating.isSuccessfulRecall }.count
        return OutcomeSplit(right: right, wrong: logs.count - right)
    }

    static func countedSeconds(_ log: ReviewLog) -> Double {
        min(max(log.answerDurationSeconds, 0), maxSecondsPerAnswer)
    }

    /// Consecutive study days with at least one answer, ending today (or yesterday,
    /// so a streak is not lost before the first answer of today).
    static func streak(
        _ logs: [ReviewLog],
        dayStartHour: Int,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let days = Set(logs.map { DeckStats.dayStart(for: $0.reviewedAt, dayStartHour: dayStartHour, calendar: calendar) })
        var cursor = DeckStats.dayStart(for: now, dayStartHour: dayStartHour, calendar: calendar)
        if !days.contains(cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
        }
        var count = 0
        while days.contains(cursor) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    /// One entry per study day for the last `days` days, oldest first, including empty days.
    static func daily(
        _ logs: [ReviewLog],
        days: Int,
        dayStartHour: Int,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [DayCount] {
        let today = DeckStats.dayStart(for: now, dayStartHour: dayStartHour, calendar: calendar)
        let first = calendar.date(byAdding: .day, value: -(max(days, 1) - 1), to: today) ?? today
        var buckets: [Date: DayCount] = [:]
        var day = first
        while day <= today {
            buckets[day] = DayCount(day: day, reviews: 0, studySeconds: 0)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        for log in logs {
            let key = DeckStats.dayStart(for: log.reviewedAt, dayStartHour: dayStartHour, calendar: calendar)
            guard var entry = buckets[key] else { continue }
            entry.reviews += 1
            entry.studySeconds += countedSeconds(log)
            buckets[key] = entry
        }
        return buckets.values.sorted { $0.day < $1.day }
    }

    /// Answers per hour of the day, index 0 to 23, using the device's calendar.
    static func hourCounts(_ logs: [ReviewLog], calendar: Calendar = .current) -> [Int] {
        var counts = Array(repeating: 0, count: 24)
        for log in logs {
            counts[calendar.component(.hour, from: log.reviewedAt)] += 1
        }
        return counts
    }

    /// Accuracy and study time per deck, sorted weakest first (decks with enough answers
    /// before the rest). Deck names come from `names`; unknown decks are labeled "Deleted deck".
    static func accuracyByDeck(_ logs: [ReviewLog], names: [UUID: String]) -> [DeckAccuracy] {
        var grouped: [String: DeckAccuracy] = [:]
        for log in logs {
            let key = log.deckID?.uuidString ?? "none"
            var entry = grouped[key] ?? DeckAccuracy(
                deckID: log.deckID,
                deckName: log.deckID.flatMap { names[$0] } ?? "Deleted deck",
                total: 0, right: 0, studySeconds: 0
            )
            entry.total += 1
            if log.rating.isSuccessfulRecall { entry.right += 1 }
            entry.studySeconds += countedSeconds(log)
            grouped[key] = entry
        }
        return grouped.values.sorted { lhs, rhs in
            let lRanked = lhs.total >= minAnswersToRank
            let rRanked = rhs.total >= minAnswersToRank
            if lRanked != rRanked { return lRanked }
            if lhs.rate != rhs.rate { return lhs.rate < rhs.rate }
            return lhs.deckName < rhs.deckName
        }
    }

    /// The decks to call out as weak: the two lowest-accuracy decks with enough answers,
    /// and only if they are below 80%.
    static func weakestDeckIDs(_ accuracy: [DeckAccuracy]) -> Set<String> {
        let ranked = accuracy.filter { $0.total >= minAnswersToRank && $0.rate < 0.8 }
        return Set(ranked.prefix(2).map(\.id))
    }
}
