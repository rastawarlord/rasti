//
//  StudyInsightsTests.swift
//  RastiTests
//
//  Streak, right vs wrong, daily totals, time of day, study time and per-deck accuracy.
//

import Foundation
import Testing
@testable import Rasti

@Suite("Study insights")
@MainActor
struct StudyInsightsTests {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    /// Noon UTC on 2026-12-20, so day boundaries (4 am) are not close.
    let now = Date(timeIntervalSince1970: 1_797_595_200)

    private func log(_ rating: Rating, daysAgo: Int = 0, hour: Int = 12, seconds: Double = 10, deck: UUID? = nil) -> ReviewLog {
        var date = calendar.date(byAdding: .day, value: -daysAgo, to: now)!
        date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date)!
        return ReviewLog(
            rating: rating, studyMode: .flip, template: .forward,
            phaseBefore: .review, intervalBeforeDays: 1, intervalAfterDays: 2,
            easeBefore: 2.5, easeAfter: 2.5, answerDurationSeconds: seconds,
            deckID: deck, reviewedAt: date
        )
    }

    @Test("Right means Hard, Good or Easy; wrong means Again (same rule as retention)")
    func outcome() {
        let logs = [log(.good), log(.easy), log(.again), log(.hard)]
        let split = StudyInsights.outcome(logs)
        #expect(split.right == 3)
        #expect(split.wrong == 1)
        #expect(split.total == 4)
    }

    @Test("Streak counts consecutive study days ending today")
    func streakToday() {
        let logs = [log(.good, daysAgo: 0), log(.good, daysAgo: 1), log(.good, daysAgo: 2)]
        #expect(StudyInsights.streak(logs, dayStartHour: 4, now: now, calendar: calendar) == 3)
    }

    @Test("A streak is kept if today has no answers yet, and breaks after a gap")
    func streakYesterdayAndGap() {
        let logs = [log(.good, daysAgo: 1), log(.good, daysAgo: 2), log(.good, daysAgo: 4)]
        #expect(StudyInsights.streak(logs, dayStartHour: 4, now: now, calendar: calendar) == 2)
    }

    @Test("No answers means a streak of zero")
    func streakEmpty() {
        #expect(StudyInsights.streak([], dayStartHour: 4, now: now, calendar: calendar) == 0)
    }

    @Test("Daily totals include empty days and cap long pauses at two minutes")
    func dailyTotals() {
        let logs = [log(.good, daysAgo: 0, seconds: 10), log(.good, daysAgo: 0, seconds: 900), log(.good, daysAgo: 2, seconds: 30)]
        let days = StudyInsights.daily(logs, days: 3, dayStartHour: 4, now: now, calendar: calendar)
        #expect(days.count == 3)
        #expect(days.map(\.reviews) == [1, 0, 2])
        #expect(days.last?.studySeconds == 10 + StudyInsights.maxSecondsPerAnswer)
    }

    @Test("Answers are counted by hour of day")
    func hours() {
        let logs = [log(.good, hour: 7), log(.good, hour: 7), log(.good, hour: 21)]
        let counts = StudyInsights.hourCounts(logs, calendar: calendar)
        #expect(counts[7] == 2)
        #expect(counts[21] == 1)
        #expect(counts.reduce(0, +) == 3)
    }

    @Test("Weakest decks are the lowest accuracy with enough answers, and only under 80%")
    func weakest() {
        let strong = UUID(), weak = UUID(), few = UUID()
        var logs: [ReviewLog] = []
        logs += (0..<10).map { _ in log(.good, deck: strong) }
        logs += (0..<10).map { i in log(i < 4 ? .good : .again, deck: weak) }
        logs += [log(.again, deck: few), log(.again, deck: few)]
        let names = [strong: "Strong", weak: "Weak", few: "Few"]

        let accuracy = StudyInsights.accuracyByDeck(logs, names: names)
        let ids = StudyInsights.weakestDeckIDs(accuracy)

        #expect(ids == [weak.uuidString])
        #expect(accuracy.first?.deckName == "Weak")
        #expect(abs((accuracy.first?.rate ?? 0) - 0.4) < 0.0001)
    }

    @Test("A deck with no name is labeled as a deleted deck")
    func deletedDeck() {
        let gone = UUID()
        let accuracy = StudyInsights.accuracyByDeck([log(.good, deck: gone)], names: [:])
        #expect(accuracy.first?.deckName == "Deleted deck")
    }
}
