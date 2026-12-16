//
//  MixedModeTests.swift
//  RastiTests
//
//  A session can use one study style or rotate several. Written now, run at
//  the end of the build.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Mixed study styles")
@MainActor
struct MixedModeTests {
    let store = TestStore()
    let now = TestClock.reference

    private func deckWithCards(_ count: Int) throws -> (Deck, UserPreferences) {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        prefs.newCardsUnlimited = true
        let deck = Deck(name: "Mixed", now: now)
        store.context.insert(deck)
        for i in 1...count {
            let card = Flashcard(front: "Q\(i)", back: "A\(i)", now: now)
            store.context.insert(card)
            card.deck = deck
            card.syncScheduleStates(in: store.context, now: now)
        }
        try store.context.save()
        return (deck, prefs)
    }

    @Test("A single style gives every card that style")
    func singleStyle() throws {
        let (deck, prefs) = try deckWithCards(3)
        let session = StudySessionModel(deck: deck, modes: [.flip], preferences: prefs,
                                        context: store.context, now: now)
        #expect(session.queue.allSatisfy { $0.mode == .flip })
    }

    @Test("Several styles rotate card by card")
    func rotation() throws {
        let (deck, prefs) = try deckWithCards(4)
        let session = StudySessionModel(deck: deck, modes: [.flip, .multipleChoice], preferences: prefs,
                                        context: store.context, now: now)
        #expect(session.queue.map(\.mode) == [.flip, .multipleChoice, .flip, .multipleChoice])
    }

    @Test("The review log records the style each card was studied in")
    func logRecordsStyle() throws {
        let (deck, prefs) = try deckWithCards(2)
        let session = StudySessionModel(deck: deck, modes: [.flip, .multipleChoice], preferences: prefs,
                                        context: store.context, now: now)
        session.answer(.good, now: now)            // first card, flip
        session.answer(.good, now: now)            // second card, multiple choice
        let logs = try store.context.fetch(FetchDescriptor<ReviewLog>(
            sortBy: [SortDescriptor(\.reviewedAt)]
        ))
        #expect(logs.map(\.studyMode) == [.flip, .multipleChoice])
    }

    @Test("A matching round only collects matching cards")
    func roundOnlyMatching() throws {
        let (deck, prefs) = try deckWithCards(4)
        let session = StudySessionModel(deck: deck, modes: [.matching, .flip], preferences: prefs,
                                        context: store.context, now: now)
        // Queue is matching, flip, matching, flip: the first round stops at the flip card.
        #expect(session.roundEntries(limit: 4).count == 1)
    }

    @Test("Empty style list falls back to flip")
    func emptyFallsBack() throws {
        let (deck, prefs) = try deckWithCards(1)
        let session = StudySessionModel(deck: deck, modes: [], preferences: prefs,
                                        context: store.context, now: now)
        #expect(session.queue.first?.mode == .flip)
    }
}
