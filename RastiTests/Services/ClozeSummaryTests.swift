//
//  ClozeSummaryTests.swift
//  RastiTests
//
//  A cloze card keeps its summary, and its blank is answered by choosing an
//  option (no typed answer). Written now, run at the end of the build.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Cloze summary and dropdown answers")
@MainActor
struct ClozeSummaryTests {
    let store = TestStore()
    let now = TestClock.reference

    @Test("A cloze card keeps the summary typed in its Back field")
    func summaryKept() throws {
        let card = Flashcard(type: .cloze, front: "{{c1::Compact}} trims history", back: "Summarizes the conversation", now: now)
        store.context.insert(card)
        try store.context.save()
        #expect(card.back == "Summarizes the conversation")
    }

    @Test("The blank's dropdown options include the right answer")
    func dropdownHasAnswer() {
        var rng = SystemRandomNumberGenerator()
        let blankAnswer = "Compact"
        let question = QuizEngine.multipleChoice(
            correctAnswer: blankAnswer,
            customDistractors: ["Clear", "Init", "Config"],
            siblingAnswers: [],
            allowSiblingFill: false,
            using: &rng
        )
        #expect(question.options.contains { $0.isCorrect && $0.text == blankAnswer })
        #expect(question.options.count == 4)
    }

    @Test("A cloze summary exports and imports unchanged")
    func summaryRoundTrip() throws {
        let deck = Deck(name: "Cloze", now: now)
        store.context.insert(deck)
        let card = Flashcard(type: .cloze, front: "{{c1::Compact}} trims history", back: "Summary text", now: now)
        store.context.insert(card)
        card.deck = deck
        let data = try DeckExchange.export(decks: [deck])

        let other = TestStore()
        let report = try DeckExchange.importDecks(from: data, into: other.context, now: now)
        #expect(report.cardsCreated == 1)
        let imported = try #require(try other.context.fetch(FetchDescriptor<Flashcard>()).first)
        #expect(imported.back == "Summary text")
    }
}
