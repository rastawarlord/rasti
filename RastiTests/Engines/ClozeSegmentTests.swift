//
//  ClozeSegmentTests.swift
//  RastiTests
//

import Foundation
import Testing
@testable import Rasti

@Suite("Cloze segments and rendering")
struct ClozeSegmentTests {
    @Test("Splits text and blanks in source order")
    func segments() {
        let parsed = ClozeParser.segments(in: "{{c1::Paris}} is in {{c2::France::country}}.")
        #expect(parsed == [
            .blank(ClozeBlank(ordinal: 1, answer: "Paris", hint: nil)),
            .text(" is in "),
            .blank(ClozeBlank(ordinal: 2, answer: "France", hint: "country")),
            .text("."),
        ])
    }

    @Test("A second :: stays inside the hint")
    func extraSeparatorInHint() {
        let parsed = ClozeParser.segments(in: "{{c1::x::a::b}}")
        #expect(parsed == [.blank(ClozeBlank(ordinal: 1, answer: "x", hint: "a::b"))])
    }

    @Test("Empty answers and malformed markers stay plain text", arguments: [
        "{{c1::}}", "{{c0::zero}}", "{{c1::unclosed", "{{c1:single colon}}",
    ])
    func malformedIsText(source: String) {
        #expect(ClozeParser.ordinals(in: source).isEmpty)
        #expect(ClozeParser.segments(in: source) == [.text(source)])
    }

    @Test("Masked face blanks the target and shows the others")
    func maskedFace() {
        let segments = ClozeParser.segments(in: "{{c1::Ottawa}} is in {{c2::Canada}}")
        #expect(ClozeRenderer.maskedPlainText(segments, revealing: 1) == "[…] is in Canada")
        #expect(ClozeRenderer.maskedPlainText(segments, revealing: 2) == "Ottawa is in […]")
    }

    @Test("Hint replaces the placeholder inside the blank")
    func hintInBlank() {
        let segments = ClozeParser.segments(in: "The sun is a {{c1::star::celestial body}}")
        #expect(ClozeRenderer.maskedPlainText(segments, revealing: 1) == "The sun is a [celestial body]")
    }

    @Test("Revealed face shows every answer as plain text")
    func revealedFace() {
        let segments = ClozeParser.segments(in: "{{c1::Ottawa}} is in {{c2::Canada}}")
        #expect(String(ClozeRenderer.revealed(segments, revealing: 1).characters) == "Ottawa is in Canada")
    }

    @Test("The target blank carries its ordinal attribute on both faces")
    func blankAttribute() {
        let segments = ClozeParser.segments(in: "{{c1::Ottawa}} is in {{c2::Canada}}")
        let masked = ClozeRenderer.masked(segments, revealing: 2)
        let marked = masked.runs.filter { $0.attributes[ClozeAnswerAttribute.self] == 2 }
        #expect(marked.count == 1)
        #expect(String(masked[marked[0].range].characters) == "[…]")

        let revealed = ClozeRenderer.revealed(segments, revealing: 2)
        let revealedMarked = revealed.runs.filter { $0.attributes[ClozeAnswerAttribute.self] == 2 }
        #expect(String(revealed[revealedMarked[0].range].characters) == "Canada")
    }
}
