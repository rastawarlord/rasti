//
//  DeletionRuleTests.swift
//  RastiTests
//
//  Cascade for content, nullify for history.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Delete rules")
@MainActor
struct DeletionRuleTests {
    let store = TestStore()

    /// Deck → reversible card (2 states) → one review log on the forward state.
    private func seed() throws -> (Deck, Flashcard, ReviewLog) {
        let context = store.context
        let deck = Deck(name: "Spanish")
        let card = Flashcard(type: .reversible, front: "perro", back: "dog")
        context.insert(deck)
        context.insert(card)
        card.deck = deck
        card.syncScheduleStates(in: context)

        let log = ReviewLog(
            rating: .good, studyMode: .flip, template: .forward, phaseBefore: .review,
            intervalBeforeDays: 3, intervalAfterDays: 8, easeBefore: 2.5, easeAfter: 2.5,
            cardID: card.id, deckID: deck.id
        )
        context.insert(log)
        log.schedule = card.scheduleState(for: .forward)
        try context.save()
        return (deck, card, log)
    }

    @Test("Seed creates the expected graph")
    func seedGraph() throws {
        let (deck, card, log) = try seed()
        #expect(deck.allCards.count == 1)
        #expect(card.allScheduleStates.count == 2)
        #expect(log.schedule?.card?.deck?.name == "Spanish")
        #expect(card.scheduleState(for: .forward)?.allReviewLogs.count == 1)
    }

    @Test("Deleting a deck cascades to cards and schedule states but keeps review logs")
    func deleteDeck() throws {
        let (deck, card, _) = try seed()
        let cardID = card.id
        store.context.delete(deck)
        try store.context.save()

        #expect(try store.count(Deck.self) == 0)
        #expect(try store.count(Flashcard.self) == 0)
        #expect(try store.count(CardScheduleState.self) == 0)

        let logs = try store.context.fetch(FetchDescriptor<ReviewLog>())
        #expect(logs.count == 1)
        #expect(logs.first?.schedule == nil)
        #expect(logs.first?.cardID == cardID)
        #expect(logs.first?.countsTowardRetention == true)
    }

    @Test("Deleting a card leaves its deck intact")
    func deleteCard() throws {
        let (deck, card, _) = try seed()
        store.context.delete(card)
        try store.context.save()

        #expect(try store.count(Deck.self) == 1)
        #expect(deck.allCards.isEmpty)
        #expect(try store.count(CardScheduleState.self) == 0)
        #expect(try store.count(ReviewLog.self) == 1)
    }
}
