//
//  MatchingEngineTests.swift
//  RastiTests
//
//  Pure matching logic, plus the session's round helpers. Written now, run
//  once at the end of the build.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Matching engine")
@MainActor
struct MatchingEngineTests {
    let store = TestStore()
    let now = TestClock.reference

    private func pair(_ n: Int, answer: String? = nil) -> MatchPair {
        MatchPair(id: UUID(), prompt: "P\(n)", answer: answer ?? "A\(n)")
    }

    @Test("A round holds at most four pairs and never more than remain")
    func roundSize() {
        #expect(MatchingEngine.roundSize(remaining: 10) == 4)
        #expect(MatchingEngine.roundSize(remaining: 3) == 3)
        #expect(MatchingEngine.roundSize(remaining: 0) == 0)
        #expect(MatchingEngine.roundSize(remaining: -2) == 0)
    }

    @Test("Tiles keep every pair once in each column")
    func tilesCoverPairs() {
        var rng = SystemRandomNumberGenerator()
        let pairs = (1...4).map { pair($0) }
        let tiles = MatchingEngine.tiles(for: pairs, using: &rng)
        #expect(Set(tiles.prompts.map(\.id)) == Set(pairs.map(\.id)))
        #expect(Set(tiles.answers.map(\.id)) == Set(pairs.map(\.id)))
        #expect(tiles.prompts.count == 4)
        #expect(tiles.answers.count == 4)
    }

    @Test("Identical answer text stays distinct by id")
    func identicalAnswers() {
        var rng = SystemRandomNumberGenerator()
        let a = pair(1, answer: "same")
        let b = pair(2, answer: "same")
        let tiles = MatchingEngine.tiles(for: [a, b], using: &rng)
        let answerIDs = tiles.answers.map(\.id)
        #expect(Set(answerIDs) == [a.id, b.id])
        #expect(MatchingEngine.isMatch(promptID: a.id, answerID: a.id))
        #expect(!MatchingEngine.isMatch(promptID: a.id, answerID: b.id))
    }

    @Test("A clean pair is Good, any wrong tap makes it Again")
    func ratingFromMistakes() {
        #expect(MatchingEngine.rating(mistakes: 0) == .good)
        #expect(MatchingEngine.rating(mistakes: 1) == .again)
        #expect(MatchingEngine.rating(mistakes: 5) == .again)
    }

    @Test("roundEntries returns the next cards in queue order and answerRound rates them")
    func sessionRound() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        prefs.newCardsUnlimited = true
        let deck = Deck(name: "Round", now: now)
        store.context.insert(deck)
        for i in 1...5 {
            let card = Flashcard(front: "Q\(i)", back: "A\(i)", now: now)
            store.context.insert(card)
            card.deck = deck
            card.syncScheduleStates(in: store.context, now: now)
        }
        try store.context.save()

        let session = StudySessionModel(deck: deck, mode: .matching, preferences: prefs,
                                        context: store.context, now: now)
        let round = session.roundEntries(limit: MatchingEngine.roundSize(remaining: session.remaining))
        #expect(round.count == 4)
        #expect(round.first?.id == session.current?.id)

        session.answerRound([.good, .good, .again, .good], now: now)
        #expect(session.answeredCount == 4)
        #expect(session.ratingCounts[.again] == 1)
        // The 5th card is untouched. Good on a new card goes to the 10-minute step and
        // Again to the 1-minute step, both inside the requeue window, so all four
        // answered cards come back: 1 + 4 = 5 left.
        #expect(session.remaining == 5)
    }

    @Test("answerRound stops when the session finishes")
    func roundStopsAtEnd() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        prefs.newCardsUnlimited = true
        let deck = Deck(name: "Short", now: now)
        store.context.insert(deck)
        let card = Flashcard(front: "Q", back: "A", now: now)
        store.context.insert(card)
        card.deck = deck
        card.syncScheduleStates(in: store.context, now: now)
        try store.context.save()

        let session = StudySessionModel(deck: deck, mode: .matching, preferences: prefs,
                                        context: store.context, now: now)
        session.answerRound([.easy, .easy, .easy], now: now)
        #expect(session.isFinished)
        #expect(session.answeredCount == 1)
    }
}
