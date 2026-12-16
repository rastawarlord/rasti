//
//  QuizletImport.swift
//  Rasti
//
//  Reads a set copied from Quizlet's Export box. Quizlet's default layout is a
//  tab between term and definition, and a new line between cards. If the
//  user changed the row separator in that box, pass it in as rowSeparator.
//

import Foundation
import SwiftData

enum QuizletImport {
    struct Pair: Equatable {
        let front: String
        let back: String
    }

    /// Turns exported text into term/definition pairs. Blank rows and rows
    /// without a tab are skipped. Tabs after the first stay in the definition.
    static func parse(_ text: String, rowSeparator: String? = nil) -> [Pair] {
        let separator = rowSeparator?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rows = separator.isEmpty
            ? text.components(separatedBy: .newlines)
            : text.components(separatedBy: separator)
        return rows.compactMap { row in
            let parts = row.components(separatedBy: "\t")
            guard parts.count >= 2 else { return nil }
            let front = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let back = parts.dropFirst().joined(separator: "\t")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !front.isEmpty, !back.isEmpty else { return nil }
            return Pair(front: front, back: back)
        }
    }

    /// Creates one deck with a basic card for each pair. Returns the number of cards added.
    @discardableResult
    static func importDeck(named name: String, pairs: [Pair], into context: ModelContext) throws -> Int {
        let existing = (try? context.fetchCount(FetchDescriptor<Deck>())) ?? 0
        let deck = Deck(name: name.isEmpty ? "Quizlet deck" : name, sortOrder: existing)
        context.insert(deck)
        for pair in pairs {
            let card = Flashcard(type: .basic, front: pair.front, back: pair.back)
            context.insert(card)
            card.deck = deck
            _ = card.syncScheduleStates(in: context)
        }
        try context.save()
        return pairs.count
    }
}
