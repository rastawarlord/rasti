//
//  ClozeRenderer.swift
//  Rasti
//
//  Builds the two faces of one cloze study item:
//  * masked:   the prompt with the target group blanked out.
//  * revealed: the same text with the target group's answer shown.
//  Groups other than the target always show their answers, as in Anki.
//
//  Output is `AttributedString`, not a SwiftUI view, so the Engines layer
//  stays UI-free. Each blank range carries the `ClozeAnswerAttribute` value
//  (its ordinal). The Views layer uses that to draw the pill styling, and
//  tests can locate the blank without string matching.
//
//  Masked blank text: the hint in brackets when a hint exists, otherwise
//  `blankPlaceholder`. The placeholder text is a design choice still open
//  (see the Milestone 2 questions), so it is a parameter with a default.
//

import Foundation

/// Marks which cloze group a range of text belongs to.
enum ClozeAnswerAttribute: AttributedStringKey {
    typealias Value = Int
    static let name = "rasti.clozeOrdinal"
}

enum ClozeRenderer {
    static let blankPlaceholder = "[…]"

    /// Masked face: target blanked, other groups shown.
    static func masked(
        _ segments: [ClozeSegment],
        revealing ordinal: Int,
        blankPlaceholder: String = ClozeRenderer.blankPlaceholder
    ) -> AttributedString {
        render(segments, target: ordinal, showTarget: false, blankPlaceholder: blankPlaceholder)
    }

    /// Revealed face: every group shown, target included.
    static func revealed(_ segments: [ClozeSegment], revealing ordinal: Int) -> AttributedString {
        render(segments, target: ordinal, showTarget: true, blankPlaceholder: blankPlaceholder)
    }

    /// Plain string of the masked face, for prompts and tests.
    static func maskedPlainText(
        _ segments: [ClozeSegment],
        revealing ordinal: Int,
        blankPlaceholder: String = ClozeRenderer.blankPlaceholder
    ) -> String {
        String(masked(segments, revealing: ordinal, blankPlaceholder: blankPlaceholder).characters)
    }

    private static func render(
        _ segments: [ClozeSegment],
        target: Int,
        showTarget: Bool,
        blankPlaceholder: String
    ) -> AttributedString {
        var result = AttributedString()
        for segment in segments {
            switch segment {
            case .text(let text):
                result += AttributedString(text)

            case .blank(let blank):
                if blank.ordinal == target && !showTarget {
                    var piece = AttributedString(blank.hint.map { "[\($0)]" } ?? blankPlaceholder)
                    piece[ClozeAnswerAttribute.self] = blank.ordinal
                    result += piece
                } else {
                    var piece = AttributedString(blank.answer)
                    if blank.ordinal == target {
                        piece[ClozeAnswerAttribute.self] = blank.ordinal
                    }
                    result += piece
                }
            }
        }
        return result
    }
}
