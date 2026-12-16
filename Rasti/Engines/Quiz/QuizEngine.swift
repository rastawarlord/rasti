//
//  QuizEngine.swift
//  Rasti
//
//  Builds multiple-choice questions. Pure: it takes strings and an injected
//  random generator, so tests can fix the shuffle with a seed.
//
//  Distractor order:
//  1. The card's own custom distractors (what the user chose).
//  2. Answers from sibling cards in the same deck, if `allowSiblingFill`
//     is true (the card's `usesAutoDistractors` flag).
//  Duplicates of the correct answer are removed case-insensitively, so
//  "Paris" and "paris" never appear as two different options.
//
//  Small decks: when there are not enough distractors, the question has
//  fewer than `optionCount` options and `isComplete` is false. The engine
//  does not invent answers. What the UI does with an incomplete question is
//  still open (see Milestone 2 questions).
//

import Foundation

struct QuizOption: Equatable, Sendable {
    let text: String
    let isCorrect: Bool
}

struct MultipleChoiceQuestion: Equatable, Sendable {
    let options: [QuizOption]
    let requestedOptionCount: Int

    /// Index of the correct option in `options`. Exactly one option is correct.
    var correctIndex: Int {
        options.firstIndex(where: \.isCorrect) ?? 0
    }

    /// True when there are as many options as requested.
    var isComplete: Bool { options.count == requestedOptionCount }
}

enum QuizEngine {
    static let defaultOptionCount = 4

    /// Builds one question. The correct answer is always present exactly once.
    static func multipleChoice<G: RandomNumberGenerator>(
        correctAnswer: String,
        customDistractors: [String],
        siblingAnswers: [String],
        allowSiblingFill: Bool = true,
        optionCount: Int = QuizEngine.defaultOptionCount,
        using rng: inout G
    ) -> MultipleChoiceQuestion {
        let count = max(2, optionCount)
        let correctText = correctAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        var seen: Set<String> = [key(correctText)]
        var distractors: [String] = []

        func take(from candidates: [String]) {
            for candidate in candidates.shuffled(using: &rng) {
                guard distractors.count < count - 1 else { return }
                let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, seen.insert(key(trimmed)).inserted else { continue }
                distractors.append(trimmed)
            }
        }

        take(from: customDistractors)
        if allowSiblingFill {
            take(from: siblingAnswers)
        }

        var options = ([correctText] + distractors).map { text in
            QuizOption(text: text, isCorrect: text == correctText)
        }
        options.shuffle(using: &rng)
        return MultipleChoiceQuestion(options: options, requestedOptionCount: count)
    }

    /// Comparison key: trimmed, case-insensitive. Used for duplicate detection only.
    static func key(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
