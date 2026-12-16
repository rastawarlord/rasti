//
//  CoverageGapTests.swift
//  RastiTests
//
//  Tests for logic that the first suites did not reach: deck counts, the
//  study-day boundary, preference accessors, schedule sync edge cases and
//  quiz distractor choice. Written now, run once at the end of the build.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Coverage gaps")
@MainActor
struct CoverageGapTests {
    let store = TestStore()
    let now = TestClock.reference

    private func utcCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        var parts = DateComponents()
        parts.year = year; parts.month = month; parts.day = day; parts.hour = hour
        return utcCalendar().date(from: parts)!
    }

    // MARK: - DeckStats

    @Test("Counts split by phase and skip suspended cards")
    func deckCounts() throws {
        let deck = Deck(name: "Counts", now: now)
        store.context.insert(deck)

        let fresh = Flashcard(front: "new", back: "a", now: now)
        store.context.insert(fresh)
        fresh.deck = deck
        fresh.syncScheduleStates(in: store.context, now: now)

        let learning = Flashcard(front: "learning", back: "b", now: now)
        store.context.insert(learning)
        learning.deck = deck
        learning.syncScheduleStates(in: store.context, now: now)
        learning.allScheduleStates.first?.phase = .learning

        let review = Flashcard(front: "review", back: "c", now: now)
        store.context.insert(review)
        review.deck = deck
        review.syncScheduleStates(in: store.context, now: now)
        if let state = review.allScheduleStates.first {
            state.phase = .review
            state.dueDate = now.addingTimeInterval(-86_400)
        }

        let hidden = Flashcard(front: "hidden", back: "d", now: now)
        store.context.insert(hidden)
        hidden.deck = deck
        hidden.isSuspended = true
        hidden.syncScheduleStates(in: store.context, now: now)

        let counts = DeckStats.counts(for: deck, now: now)
        #expect(counts.new == 1)
        #expect(counts.learning == 1)
        #expect(counts.due == 1)
        #expect(counts.total == 3)
    }

    @Test("Study day starts at the chosen hour, not midnight")
    func dayStartBoundary() {
        let calendar = utcCalendar()
        // 02:00 is before a 04:00 day start, so the study day began yesterday at 04:00.
        #expect(DeckStats.dayStart(for: date(2026, 12, 15, 2), dayStartHour: 4, calendar: calendar)
                == date(2026, 12, 14, 4))
        // 10:00 is after the day start, so the study day began today at 04:00.
        #expect(DeckStats.dayStart(for: date(2026, 12, 15, 10), dayStartHour: 4, calendar: calendar)
                == date(2026, 12, 15, 4))
    }

    @Test("Out-of-range day start hour is clamped")
    func dayStartClamp() {
        let calendar = utcCalendar()
        let early = DeckStats.dayStart(for: date(2026, 12, 15, 10), dayStartHour: 99, calendar: calendar)
        #expect(early <= date(2026, 12, 15, 10))
    }

    // MARK: - UserPreferences accessors

    @Test("Swipe mapping defaults to the standard ratings and can be changed")
    func swipeMapping() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        #expect(prefs.rating(for: .left) == .again)
        #expect(prefs.rating(for: .up) == .easy)
        prefs.setRating(.hard, for: .right)
        #expect(prefs.rating(for: .right) == .hard)
    }

    @Test("Daily limits: unlimited maps to nil, numbers are kept")
    func dailyLimits() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        prefs.newCardsUnlimited = true
        prefs.reviewsPerDay = 150
        #expect(prefs.dailyLimits.newCardsPerDay == nil)
        #expect(prefs.dailyLimits.reviewsPerDay == 150)

        prefs.dailyLimits = DailyLimits(newCardsPerDay: 7, reviewsPerDay: nil)
        #expect(prefs.newCardsUnlimited == false)
        #expect(prefs.newCardsPerDay == 7)
        #expect(prefs.reviewsUnlimited == true)
    }

    @Test("Scheduler settings written back are repaired before storage")
    func schedulerSettingsWriteBack() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        var settings = prefs.schedulerSettings
        settings.minimumEase = .nan
        prefs.schedulerSettings = settings
        #expect(prefs.minimumEase == SchedulerSettings.default.minimumEase)
    }

    @Test("Typed accessors fall back on unknown stored values")
    func typedAccessorFallbacks() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        prefs.appearanceRaw = "neon"
        prefs.defaultStudyModeRaw = "unknown"
        prefs.cardOrderRaw = "unknown"
        #expect(prefs.appearance == .dark)
        #expect(prefs.defaultStudyMode == .flip)
        #expect(prefs.cardOrder == .dueDate)

        prefs.appearance = .light
        prefs.cardOrder = .created
        #expect(prefs.appearanceRaw == "light")
        #expect(prefs.cardOrderRaw == "created")
    }

    @Test("Canonical preferences pick the oldest record")
    func canonicalPreferences() {
        let older = UserPreferences(now: now.addingTimeInterval(-100))
        let newer = UserPreferences(now: now)
        #expect(UserPreferences.canonical(among: [newer, older]) === older)
        #expect(UserPreferences.canonical(among: []) == nil)
    }

    // MARK: - Touch helpers

    @Test("touch() moves the modified date forward")
    func touchUpdates() {
        let deck = Deck(name: "T", now: now)
        let later = now.addingTimeInterval(60)
        deck.touch(later)
        #expect(deck.modifiedAt == later)

        let card = Flashcard(front: "f", back: "b", now: now)
        card.touch(later)
        #expect(card.modifiedAt == later)
    }

    // MARK: - Schedule sync edge cases

    @Test("Removing a cloze blank deletes its obsolete schedule state")
    func clozeShrinks() throws {
        let card = Flashcard(type: .cloze, front: "{{c1::a}} {{c2::b}}", now: now)
        store.context.insert(card)
        card.syncScheduleStates(in: store.context, now: now)
        #expect(card.allScheduleStates.count == 2)

        card.front = "{{c1::a}}"
        let result = card.syncScheduleStates(in: store.context, now: now)
        #expect(result.removedObsolete == [.cloze(2)])
        #expect(result.changedAnything)
        try store.context.save()
        #expect(try store.count(CardScheduleState.self) == 1)
    }

    @Test("A duplicate schedule state is removed and counted")
    func duplicateRemoved() throws {
        let card = Flashcard(front: "f", back: "b", now: now)
        store.context.insert(card)
        card.syncScheduleStates(in: store.context, now: now)

        let extra = CardScheduleState(template: .forward, now: now)
        store.context.insert(extra)
        extra.card = card
        card.scheduleStates?.append(extra)

        let result = card.syncScheduleStates(in: store.context, now: now)
        #expect(result.removedDuplicates == 1)
        try store.context.save()
        #expect(try store.count(CardScheduleState.self) == 1)
    }

    @Test("A clean sync reports no change")
    func cleanSync() throws {
        let card = Flashcard(front: "f", back: "b", now: now)
        store.context.insert(card)
        card.syncScheduleStates(in: store.context, now: now)
        let result = card.syncScheduleStates(in: store.context, now: now)
        #expect(!result.changedAnything)
    }

    // MARK: - Quiz distractors

    @Test("Custom wrong answers are used and sibling answers are not, when sibling fill is off")
    func customOnlyDistractors() {
        var rng = SystemRandomNumberGenerator()
        let question = QuizEngine.multipleChoice(
            correctAnswer: "right",
            customDistractors: ["w1", "w2", "w3"],
            siblingAnswers: ["other"],
            allowSiblingFill: false,
            using: &rng
        )
        let texts = Set(question.options.map(\.text))
        #expect(texts == ["right", "w1", "w2", "w3"])
        #expect(question.isComplete)
        #expect(question.correctIndex < question.options.count)
    }

    @Test("Duplicate and blank distractors are dropped")
    func distractorsDeduplicated() {
        var rng = SystemRandomNumberGenerator()
        let question = QuizEngine.multipleChoice(
            correctAnswer: "Right",
            customDistractors: ["right", "  ", "wrong"],
            siblingAnswers: [],
            allowSiblingFill: false,
            optionCount: 3,
            using: &rng
        )
        #expect(question.options.count == 2)
        #expect(question.options.contains { $0.text == "wrong" })
    }
}
