//
//  ClozeParserTests.swift
//  RastiTests
//

import Testing
@testable import Rasti

@Suite("Cloze ordinal scanning")
struct ClozeParserTests {
    @Test("Finds distinct ordinals in ascending order", arguments: [
        ("{{c1::Paris}} is the capital of {{c2::France}}", [1, 2]),
        ("{{c2::b}} {{c1::a}} {{c2::again}}", [1, 2]),
        ("{{c1::answer::hint}}", [1]),
        ("{{c10::ten}} and {{c3::three}}", [3, 10]),
        ("Plain text with no clozes", []),
        ("", []),
    ])
    func ordinals(text: String, expected: [Int]) {
        #expect(ClozeParser.ordinals(in: text) == expected)
    }

    @Test("Rejects malformed markers", arguments: [
        "{{c0::zero is not a group}}",
        "{{c::missing digits}}",
        "{{c1:single colon}}",
        "{{cx::letters}}",
        "{c1::single brace}",
    ])
    func malformed(text: String) {
        #expect(ClozeParser.ordinals(in: text).isEmpty)
    }

    @Test("Handles non-ASCII text around markers")
    func unicode() {
        #expect(ClozeParser.ordinals(in: "日本の首都は{{c1::東京}}です 🎌 {{c2::🗼}}") == [1, 2])
    }
}
