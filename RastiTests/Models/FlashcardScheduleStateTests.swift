//
//  FlashcardScheduleStateTests.swift
//  RastiTests
//
//  Independent forward/reverse and multi-cloze scheduling.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Flashcard schedule states")
@MainActor
struct FlashcardScheduleStateTests {
    let store = TestStore()

    private func makeCard(_ type: CardType, front: String = "Q", back: String = "A") throws -> Flashcard {
        let deck = Deck(name: "Test", now: TestClock.reference)
        let card = Flashcard(type: type, front: front, back: back, now: TestClock.reference)
        store.context.insert(deck)
        store.context.insert(card)
        card.deck = deck
        card.syncScheduleStates(in: store.context, now: TestClock.reference)
        try store.context.save()
        return card
    }

    private func keys(_ card: Flashcard) -> [String] {
        card.allScheduleStates.map(\.templateKey).sorted()
    }

    @Test("Basic and multiple-choice cards own one forward state")
    func basicHasOneState() throws {
        let basic = try makeCard(.basic)
        let multipleChoice = try makeCard(.multipleChoice)
        #expect(keys(basic) == ["fwd"])
        #expect(keys(multipleChoice) == ["fwd"])
    }

    @Test("New states start as new, due now, with the starting ease")
    func newStateDefaults() throws {
        let card = try makeCard(.basic)
        let state = try #require(card.scheduleState(for: .forward))
        #expect(state.phase == .new)
        #expect(state.easeFactor == 2.5)
        #expect(state.intervalDays == 0)
        #expect(state.dueDate == TestClock.reference)
        #expect(state.isDue(at: TestClock.reference))
        #expect(state.repetitions == 0 && state.lapses == 0 && state.totalReviews == 0)
    }

    @Test("Reversible cards schedule each direction independently")
    func reversibleIndependence() throws {
        let card = try makeCard(.reversible)
        #expect(keys(card) == ["fwd", "rev"])

        let forward = try #require(card.scheduleState(for: .forward))
        let reverse = try #require(card.scheduleState(for: .reverse))
        forward.phase = .review
        forward.intervalDays = 30
        forward.easeFactor = 2.8
        forward.repetitions = 4
        forward.dueDate = TestClock.reference.addingTimeInterval(30 * 86_400)
        try store.context.save()

        #expect(reverse.phase == .new)
        #expect(reverse.intervalDays == 0)
        #expect(reverse.easeFactor == 2.5)
        #expect(reverse.repetitions == 0)
        #expect(reverse.isDue(at: TestClock.reference))
        #expect(!forward.isDue(at: TestClock.reference))
    }

    @Test("Cloze notes get one state per distinct group")
    func clozeStates() throws {
        let card = try makeCard(.cloze, front: "{{c1::Ottawa}} is in {{c2::Canada}}; {{c2::Ontario}} too")
        #expect(keys(card) == ["c1", "c2"])
    }

    @Test("Editing cloze text adds new groups and retires removed ones, preserving the rest")
    func clozeEdit() throws {
        let card = try makeCard(.cloze, front: "{{c1::a}} {{c2::b}} {{c3::c}}")
        let c2 = try #require(card.scheduleState(for: .cloze(2)))
        c2.totalReviews = 5
        c2.intervalDays = 12

        card.front = "{{c2::b}} {{c3::c}} {{c4::d}}"
        let result = card.syncScheduleStates(in: store.context, now: TestClock.reference)
        try store.context.save()

        #expect(result.inserted == [.cloze(4)])
        #expect(result.removedObsolete == [.cloze(1)])
        #expect(keys(card) == ["c2", "c3", "c4"])
        #expect(card.scheduleState(for: .cloze(2))?.intervalDays == 12)
        #expect(try store.count(CardScheduleState.self) == 3)
    }

    @Test("Changing reversible to basic removes only the reverse state")
    func typeChange() throws {
        let card = try makeCard(.reversible)
        card.cardType = .basic
        let result = card.syncScheduleStates(in: store.context)
        try store.context.save()
        #expect(result.removedObsolete == [.reverse])
        #expect(keys(card) == ["fwd"])
    }

    @Test("Syncing twice is a no-op")
    func idempotent() throws {
        let card = try makeCard(.reversible)
        let second = card.syncScheduleStates(in: store.context)
        #expect(!second.changedAnything)
    }

    @Test("Sync duplicates collapse to the most-reviewed state")
    func duplicateResolution() throws {
        let card = try makeCard(.basic)
        let original = try #require(card.scheduleState(for: .forward))
        original.totalReviews = 1

        // Simulate the same template created on a second offline device.
        let fromOtherDevice = CardScheduleState(template: .forward, now: TestClock.reference)
        store.context.insert(fromOtherDevice)
        fromOtherDevice.card = card
        fromOtherDevice.totalReviews = 7
        try store.context.save()
        #expect(card.allScheduleStates.count == 2)

        let result = card.syncScheduleStates(in: store.context)
        try store.context.save()

        #expect(result.removedDuplicates == 1)
        #expect(card.allScheduleStates.count == 1)
        #expect(card.scheduleState(for: .forward)?.totalReviews == 7)
    }

    @Test("Duplicate ranking is a deterministic total order")
    func rankingIsDeterministic() {
        let a = CardScheduleState(template: .forward, now: TestClock.reference)
        let b = CardScheduleState(template: .forward, now: TestClock.reference)
        // Same reviews, same dates: falls through to UUID ordering.
        #expect(CardScheduleState.isPreferred(a, over: b) != CardScheduleState.isPreferred(b, over: a))

        b.lastReviewedAt = TestClock.reference
        #expect(CardScheduleState.isPreferred(b, over: a))
    }
}
