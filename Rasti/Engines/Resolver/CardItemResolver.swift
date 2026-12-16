//
//  CardItemResolver.swift
//  Rasti
//
//  Expands one note into the independently scheduled study items it owns:
//  * basic and multipleChoice -> one forward item
//  * reversible               -> a forward item (front -> back) and a reverse
//                                item (back -> front)
//  * cloze                    -> one item per distinct group `cN`, each with
//                                its own masked prompt and answer
//
//  The item's `template` is the exact key stored on `CardScheduleState`
//  (`fwd`, `rev`, `cN`), so the caller can match items to schedule rows
//  without any string guessing.
//
//  Why a separate resolver instead of properties on Flashcard?
//  * The expansion rules are the riskiest part of the data model. Keeping
//    them as a pure function over `CardContent` lets tests pin them down
//    exhaustively, with no database and no UI.
//  * Study modes (flip, quiz, matching) all consume the same items, so
//    they can't disagree about what a card's directions are.
//

import Foundation

/// One thing the user can be quizzed on: a single direction or cloze group.
struct StudyItem: Equatable, Sendable, Identifiable {
    let cardID: UUID
    let template: CardTemplate
    /// Prompt as plain text. For cloze items the target group is blanked.
    let prompt: String
    /// Expected answer as plain text. For cloze items: the group's answers.
    let answer: String
    /// Hint shown on demand, if any.
    let hint: String?

    var id: String { "\(cardID.uuidString)-\(template.rawValue)" }
}

enum CardItemResolver {
    static func items(for card: CardContent) -> [StudyItem] {
        switch card.type {
        case .basic, .multipleChoice:
            return [
                StudyItem(cardID: card.id, template: .forward,
                          prompt: card.front, answer: card.back, hint: card.hint),
            ]

        case .reversible:
            return [
                StudyItem(cardID: card.id, template: .forward,
                          prompt: card.front, answer: card.back, hint: card.hint),
                StudyItem(cardID: card.id, template: .reverse,
                          prompt: card.back, answer: card.front, hint: card.hint),
            ]

        case .cloze:
            let segments = ClozeParser.segments(in: card.front)
            return ClozeParser.ordinals(in: card.front).map { ordinal in
                clozeItem(cardID: card.id, ordinal: ordinal, segments: segments)
            }
        }
    }

    private static func clozeItem(cardID: UUID, ordinal: Int, segments: [ClozeSegment]) -> StudyItem {
        let blanks = segments.compactMap { segment -> ClozeBlank? in
            if case .blank(let blank) = segment, blank.ordinal == ordinal { return blank }
            return nil
        }

        // Several blanks can share one group number. They are revealed
        // together, so their answers are joined in source order, without
        // duplicates.
        var seen = Set<String>()
        let answers = blanks.map(\.answer).filter { seen.insert($0).inserted }

        return StudyItem(
            cardID: cardID,
            template: .cloze(ordinal),
            prompt: ClozeRenderer.maskedPlainText(segments, revealing: ordinal),
            answer: answers.joined(separator: ", "),
            hint: blanks.lazy.compactMap(\.hint).first
        )
    }
}
