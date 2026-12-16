//
//  DeckStats.swift
//  Rasti
//
//  Counts shown on deck rows: New, Learning, Due. Pure reads, no writes.
//

import Foundation

struct DeckCounts: Equatable, Sendable {
    var new = 0
    var learning = 0
    var due = 0
    var total: Int { new + learning + due }
}

enum DeckStats {
    static func counts(for deck: Deck, now: Date = .now) -> DeckCounts {
        var counts = DeckCounts()
        for card in deck.allCards where !card.isSuspended {
            for state in card.allScheduleStates where state.isDue(at: now) {
                switch state.phase {
                case .new: counts.new += 1
                case .learning, .relearning: counts.learning += 1
                case .review: counts.due += 1
                }
            }
        }
        return counts
    }

    /// Start of the study "day", which begins at `dayStartHour` rather than midnight.
    static func dayStart(for now: Date, dayStartHour: Int, calendar: Calendar = .current) -> Date {
        let hour = min(max(dayStartHour, 0), 23)
        let todayStart = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) ?? calendar.startOfDay(for: now)
        return todayStart <= now ? todayStart : (calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart)
    }
}
