//
//  ClozeParser.swift
//  Rasti
//
//  Turns cloze text into segments: plain text runs and blanks.
//  Syntax: `{{cN::answer}}` or `{{cN::answer::hint}}`, N >= 1.
//
//  Why a hand-written scanner instead of Regex or NSRegularExpression?
//  * No shared static regex object, so it is Sendable under Swift 6 strict
//    concurrency without annotations.
//  * Linear time: no backtracking on long notes.
//  * Anything that doesn't parse stays plain text. Users can type braces
//    freely without the card silently losing words.
//
//  Rules, chosen to match Anki's cloze behaviour:
//  * The answer runs up to the first `::` or `}}`. Everything after the
//    first `::` (up to `}}`) is the hint, so a second `::` stays in the hint.
//  * An empty answer is not a blank (`{{c1::}}` is plain text).
//  * Several blanks with the same N form one study group.
//

import Foundation

/// One blank as written in the source text.
struct ClozeBlank: Equatable, Sendable {
    let ordinal: Int
    let answer: String
    let hint: String?
}

enum ClozeSegment: Equatable, Sendable {
    case text(String)
    case blank(ClozeBlank)
}

enum ClozeParser {
    /// Splits `text` into text and blank segments, in source order.
    static func segments(in text: String) -> [ClozeSegment] {
        var result: [ClozeSegment] = []
        var pending = ""
        var index = text.startIndex

        while index < text.endIndex {
            if text[index...].hasPrefix("{{c"),
               let parsed = parseBlank(in: text, at: index) {
                if !pending.isEmpty {
                    result.append(.text(pending))
                    pending = ""
                }
                result.append(.blank(parsed.blank))
                index = parsed.end
            } else {
                pending.append(text[index])
                index = text.index(after: index)
            }
        }
        if !pending.isEmpty {
            result.append(.text(pending))
        }
        return result
    }

    /// Distinct group numbers present in `text`, ascending.
    static func ordinals(in text: String) -> [Int] {
        var found = Set<Int>()
        for segment in segments(in: text) {
            if case .blank(let blank) = segment {
                found.insert(blank.ordinal)
            }
        }
        return found.sorted()
    }

    /// Parses one blank starting at `start` (which points at "{{c").
    /// Returns nil when the text there is not a well-formed blank.
    private static func parseBlank(
        in text: String,
        at start: String.Index
    ) -> (blank: ClozeBlank, end: String.Index)? {
        var cursor = text.index(start, offsetBy: 3)   // skip "{{c"

        var digits = ""
        while cursor < text.endIndex, text[cursor].isASCII, text[cursor].isNumber {
            digits.append(text[cursor])
            cursor = text.index(after: cursor)
        }
        guard let ordinal = Int(digits), ordinal >= 1,
              text[cursor...].hasPrefix("::") else { return nil }

        cursor = text.index(cursor, offsetBy: 2)   // skip "::"
        guard let close = text.range(of: "}}", range: cursor..<text.endIndex) else { return nil }

        let body = text[cursor..<close.lowerBound]
        let answer: String
        let hint: String?
        if let separator = body.range(of: "::") {
            answer = String(body[..<separator.lowerBound])
            let hintText = String(body[separator.upperBound...])
            hint = hintText.isEmpty ? nil : hintText
        } else {
            answer = String(body)
            hint = nil
        }
        guard !answer.isEmpty else { return nil }

        return (ClozeBlank(ordinal: ordinal, answer: answer, hint: hint), close.upperBound)
    }
}
