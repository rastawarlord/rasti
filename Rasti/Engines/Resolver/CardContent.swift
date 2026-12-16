//
//  CardContent.swift
//  Rasti
//
//  A plain snapshot of a note's text, built by the ViewModel from a
//  `Flashcard`. The resolver takes this instead of the @Model so Engines
//  never import SwiftData and stay pure and testable.
//

import Foundation

struct CardContent: Equatable, Sendable {
    let id: UUID
    let type: CardType
    /// Prompt side for basic and reversible cards. Full cloze text for cloze cards.
    let front: String
    /// Answer side for basic and reversible cards. Unused for cloze.
    let back: String
    /// The card's optional hint (basic and reversible). Cloze blanks carry their own hints.
    let hint: String?

    init(id: UUID, type: CardType, front: String, back: String = "", hint: String? = nil) {
        self.id = id
        self.type = type
        self.front = front
        self.back = back
        self.hint = hint
    }
}
