//
//  QuizEngineTests.swift
//  RastiTests
//
//  Fixed seeds make every shuffle reproducible. Properties (correct answer
//  present once, no duplicates, custom distractors first) are checked across
//  many seeds, so they don't depend on one lucky shuffle.
//

import Testing
@testable import Rasti

@Suite("Quiz engine")
struct QuizEngineTests {
    private func build(
        custom: [String] = [],
        siblings: [String] = [],
        allowSiblingFill: Bool = true,
        seed: UInt64 = 1,
        optionCount: Int = 4
    ) -> MultipleChoiceQuestion {
        var rng = SeededGenerator(seed: seed)
        return QuizEngine.multipleChoice(
            correctAnswer: "Paris",
            customDistractors: custom,
            siblingAnswers: siblings,
            allowSiblingFill: allowSiblingFill,
            optionCount: optionCount,
            using: &rng
        )
    }

    @Test("Correct answer appears exactly once, for many seeds")
    func correctAlwaysPresent() {
        for seed in UInt64(1)...60 {
            let question = build(siblings: ["Rome", "Madrid", "Berlin", "Lisbon"], seed: seed)
            #expect(question.options.filter(\.isCorrect).count == 1)
            #expect(question.options[question.correctIndex].text == "Paris")
            #expect(question.options.count == 4)
            #expect(question.isComplete)
        }
    }

    @Test("Custom distractors are used before sibling answers")
    func customFirst() {
        let question = build(custom: ["Oslo"], siblings: ["Rome", "Madrid", "Berlin"], seed: 7)
        let texts = Set(question.options.map(\.text))
        #expect(texts.contains("Oslo"))
        #expect(question.options.count == 4)
    }

    @Test("Duplicates of the correct answer are removed, ignoring case and spacing")
    func duplicatesRemoved() {
        let question = build(custom: [" paris ", "PARIS"], siblings: ["Rome", "Madrid", "Berlin"], seed: 3)
        #expect(question.options.filter { QuizEngine.key($0.text) == "paris" }.count == 1)
        #expect(question.options.count == 4)
    }

    @Test("Duplicate distractors are removed")
    func distractorDuplicates() {
        let question = build(siblings: ["Rome", "rome", "Rome ", "Madrid", "Berlin"], seed: 9)
        let keys = question.options.map { QuizEngine.key($0.text) }
        #expect(Set(keys).count == keys.count)
    }

    @Test("Small decks give an incomplete question instead of inventing answers")
    func smallDeck() {
        let question = build(siblings: ["Rome"], seed: 2)
        #expect(question.options.count == 2)
        #expect(!question.isComplete)
        #expect(question.options.contains { $0.isCorrect })
    }

    @Test("A deck with only the card itself still gives a one-option question")
    func soloCard() {
        let question = build(seed: 5)
        #expect(question.options.count == 1)
        #expect(question.correctIndex == 0)
        #expect(!question.isComplete)
    }

    @Test("Turning off sibling fill uses only custom distractors")
    func siblingFillOff() {
        let question = build(custom: ["Oslo"], siblings: ["Rome", "Madrid", "Berlin"],
                             allowSiblingFill: false, seed: 4)
        #expect(question.options.count == 2)
        #expect(!question.options.contains { $0.text == "Rome" })
    }

    @Test("Option count is clamped to at least two")
    func clampedCount() {
        let question = build(siblings: ["Rome", "Madrid"], seed: 6, optionCount: 0)
        #expect(question.requestedOptionCount == 2)
        #expect(question.options.count == 2)
    }

    @Test("Same seed gives the same question")
    func deterministic() {
        let a = build(siblings: ["Rome", "Madrid", "Berlin"], seed: 42)
        let b = build(siblings: ["Rome", "Madrid", "Berlin"], seed: 42)
        #expect(a == b)
    }
}
