//
//  SlashCommandDeckTests.swift
//  RastiTests
//
//  Imports Decks/claude-code-slash-commands.json and studies it end to end:
//  the first real deck the app is tested with.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Claude Code slash-command deck")
@MainActor
struct SlashCommandDeckTests {
    let store = TestStore()
    let now = TestClock.reference

    /// The deck file sits at the repo root, two folders above this test file.
    private func deckData() throws -> Data {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Services
            .deletingLastPathComponent()   // RastiTests
            .deletingLastPathComponent()   // repo root
        return try Data(contentsOf: root.appendingPathComponent("Decks/claude-code-slash-commands.json"))
    }

    private func importedDeck() throws -> (Deck, UserPreferences) {
        let report = try DeckExchange.importDecks(from: deckData(), into: store.context, now: now)
        #expect(report.decksCreated == 1)
        #expect(report.cardsCreated == 55)
        #expect(report.cardsSkipped == 0)
        let deck = try #require(try store.context.fetch(FetchDescriptor<Deck>()).first)
        let prefs = try UserPreferences.fetchOrCreate(in: store.context, now: now)
        prefs.newCardsUnlimited = true
        return (deck, prefs)
    }

    @Test("Deck imports with every command as a new card")
    func imports() throws {
        let (deck, _) = try importedDeck()
        #expect(deck.name == "Claude Code Slash Commands")
        let counts = DeckStats.counts(for: deck, now: now)
        #expect(counts.new == 55)
        #expect(deck.allCards.allSatisfy { $0.front.hasPrefix("/") })
    }

    @Test("Each card's back is a non-empty description")
    func backsFilled() throws {
        let (deck, _) = try importedDeck()
        #expect(deck.allCards.allSatisfy { !$0.back.isEmpty })
    }

    @Test("Good on every card graduates all 55 commands: two learning steps each, 110 answers and logs")
    func studyEndToEnd() throws {
        let (deck, prefs) = try importedDeck()
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        #expect(session.queue.count == 55)

        var guardCount = 0
        while !session.isFinished && guardCount < 200 {
            session.answer(.good, now: now)
            guardCount += 1
        }
        #expect(session.isFinished)
        // Learning steps are [1, 10] minutes. Good on a new card moves it to the
        // 10-minute step, which is inside the requeue window, so each card is
        // answered twice before it graduates.
        #expect(session.answeredCount == 110)
        #expect(try store.count(ReviewLog.self) == 110)
        #expect(deck.allCards.allSatisfy { $0.allScheduleStates.allSatisfy { $0.phase == .review } })
        #expect(DeckStats.counts(for: deck, now: now.addingTimeInterval(2 * 86_400)).new == 0)
    }

    @Test("Again on a card brings it back in the same session")
    func againRequeuesCommand() throws {
        let (deck, prefs) = try importedDeck()
        let session = StudySessionModel(deck: deck, mode: .flip, preferences: prefs, context: store.context, now: now)
        let first = try #require(session.current?.card.front)
        session.answer(.again, now: now)
        #expect(session.queue.last?.card.front == first)
    }

    @Test("Multiple-choice question for /compact offers four options with the right answer")
    func quizQuestion() throws {
        let (deck, prefs) = try importedDeck()
        let session = StudySessionModel(deck: deck, mode: .multipleChoice, preferences: prefs, context: store.context, now: now)
        guard let index = session.queue.firstIndex(where: { $0.card.front == "/compact" }) else {
            Issue.record("/compact card not in queue")
            return
        }
        // Advance the session to the /compact card by answering the earlier ones.
        for _ in 0..<index { session.answer(.good, now: now) }
        let question = try #require(session.currentQuestion)
        #expect(session.current?.card.front == "/compact")
        #expect(question.options.count == 4)
        #expect(question.options.contains { $0.isCorrect && $0.text == session.current?.item.answer })
    }
}
