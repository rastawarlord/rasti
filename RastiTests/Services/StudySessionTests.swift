//
//  StudySessionTests.swift
//  RastiTests
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Study session and deck exchange")
@MainActor
struct StudySessionTests {
    let store = TestStore()
    let now = TestClock.reference

    private func makeDeck(cards: Int = 3) throws -> (Deck, UserPreferences) {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        let deck = Deck(name: "Test", now: now)
        store.context.insert(deck)
        for i in 1...cards {
            let card = Flashcard(type: .basic, front: "Q\(i)", back: "A\(i)", now: now)
            store.context.insert(card)
            card.deck = deck
            card.syncScheduleStates(in: store.context, now: now)
        }
        try store.context.save()
        return (deck, prefs)
    }

    @Test("New cards are queued and counted")
    func queueAndCounts() throws {
        let (deck, prefs) = try makeDeck()
        #expect(DeckStats.counts(for: deck, now: now).new == 3)
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        #expect(session.queue.count == 3)
        #expect(session.current != nil)
    }

    @Test("Answering Easy updates the schedule and writes one review log")
    func answerWritesLog() throws {
        let (deck, prefs) = try makeDeck(cards: 1)
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        let state = try #require(session.current?.state)
        session.answer(.easy, now: now)
        #expect(state.phase == .review)
        #expect(state.intervalDays == 4)
        #expect(state.totalReviews == 1)
        #expect(try store.count(ReviewLog.self) == 1)
        #expect(session.isFinished)
    }

    @Test("Again on a new card requeues it in the same session")
    func againRequeues() throws {
        let (deck, prefs) = try makeDeck(cards: 1)
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        session.answer(.again, now: now)
        #expect(!session.isFinished)
        #expect(session.remaining == 1)
    }

    @Test("Undo restores the schedule and removes the log")
    func undo() throws {
        let (deck, prefs) = try makeDeck(cards: 1)
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        let state = try #require(session.current?.state)
        session.answer(.easy, now: now)
        session.undo()
        #expect(state.phase == .new)
        #expect(state.totalReviews == 0)
        #expect(try store.count(ReviewLog.self) == 0)
        #expect(session.current != nil)
        #expect(session.answeredCount == 0)
    }

    @Test("Daily new-card limit caps the queue")
    func newCardLimit() throws {
        let (deck, prefs) = try makeDeck(cards: 5)
        prefs.newCardsPerDay = 2
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        #expect(session.queue.count == 2)
    }

    @Test("Unlimited new cards ignores the cap")
    func unlimited() throws {
        let (deck, prefs) = try makeDeck(cards: 5)
        prefs.newCardsPerDay = 2
        prefs.newCardsUnlimited = true
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        #expect(session.queue.count == 5)
    }

    @Test("Quiz mode builds a question containing the right answer")
    func quizQuestion() throws {
        let (deck, prefs) = try makeDeck()
        let session = StudySessionModel(deck: deck, mode: .multipleChoice, preferences: prefs, context: store.context, now: now)
        let question = try #require(session.currentQuestion)
        let answer = try #require(session.current?.item.answer)
        #expect(question.options.contains { $0.isCorrect && $0.text == answer })
        #expect(question.options.count == 3)  // only 3 distinct answers in this deck
    }

    @Test("Export then import round-trips content")
    func roundTrip() throws {
        let (deck, _) = try makeDeck()
        let cloze = Flashcard(type: .cloze, front: "{{c1::Rasti}} is an {{c2::app}}", now: now)
        store.context.insert(cloze)
        cloze.deck = deck
        let data = try DeckExchange.export(decks: [deck])

        let other = TestStore()
        let report = try DeckExchange.importDecks(from: data, into: other.context, now: now)
        #expect(report == ImportReport(decksCreated: 1, cardsCreated: 4, cardsSkipped: 0))
        let imported = try #require(try other.context.fetch(FetchDescriptor<Deck>()).first)
        #expect(imported.allCards.count == 4)
        #expect(DeckStats.counts(for: imported, now: now).new == 5)  // 3 basic + 2 cloze items
    }

    @Test("Import rejects non-deck JSON and skips unstudyable cards")
    func importValidation() throws {
        #expect(throws: DeckExchangeError.self) {
            try DeckExchange.importDecks(from: Data("{\"format\":\"other\",\"version\":1,\"decks\":[]}".utf8), into: store.context)
        }
        let json = """
        {"format":"rasti-deck","version":1,"decks":[{"name":"D","cards":[
          {"front":"ok","back":"yes"},{"front":"","back":"x"},{"type":"cloze","front":"no blanks"}]}]}
        """
        let report = try DeckExchange.importDecks(from: Data(json.utf8), into: store.context, now: now)
        #expect(report.cardsCreated == 1)
        #expect(report.cardsSkipped == 2)
    }
}
