//
//  CardItemResolverTests.swift
//  RastiTests
//
//  Pins the expansion rules: which directions and cloze groups each card type
//  owns, and what the user is asked on each.
//

import Foundation
import Testing
@testable import Rasti

@Suite("Card item resolver")
struct CardItemResolverTests {
    private let id = UUID(uuidString: "00000000-0000-0000-0000-000000000042")!

    @Test("Basic and multiple-choice cards yield one forward item")
    func singleDirection() {
        for type in [CardType.basic, .multipleChoice] {
            let items = CardItemResolver.items(for: CardContent(id: id, type: type, front: "Q", back: "A", hint: "h"))
            #expect(items == [StudyItem(cardID: id, template: .forward, prompt: "Q", answer: "A", hint: "h")])
        }
    }

    @Test("Reversible cards yield independent forward and reverse items")
    func reversible() {
        let items = CardItemResolver.items(for: CardContent(id: id, type: .reversible, front: "perro", back: "dog"))
        #expect(items.map(\.template) == [.forward, .reverse])
        #expect(items[0].prompt == "perro" && items[0].answer == "dog")
        #expect(items[1].prompt == "dog" && items[1].answer == "perro")
    }

    @Test("Each cloze group becomes its own item, with the others shown")
    func clozeGroups() {
        let items = CardItemResolver.items(for: CardContent(
            id: id, type: .cloze, front: "{{c1::Ottawa}} is in {{c2::Canada}}"
        ))
        #expect(items.map(\.template) == [.cloze(1), .cloze(2)])
        #expect(items[0].prompt == "[…] is in Canada")
        #expect(items[0].answer == "Ottawa")
        #expect(items[1].prompt == "Ottawa is in […]")
        #expect(items[1].answer == "Canada")
    }

    @Test("Blanks sharing a group number form one item with joined answers")
    func sharedGroup() {
        let items = CardItemResolver.items(for: CardContent(
            id: id, type: .cloze, front: "{{c1::red}} and {{c1::red}} and {{c1::blue::colour}}"
        ))
        #expect(items.count == 1)
        #expect(items[0].answer == "red, blue")
        #expect(items[0].hint == "colour")
    }

    @Test("Cloze card with no valid blanks yields no items")
    func noBlanks() {
        #expect(CardItemResolver.items(for: CardContent(id: id, type: .cloze, front: "Nothing here {{x}}")).isEmpty)
    }

    @Test("Items are identified by card and template, so they never collide")
    func stableIdentity() {
        let items = CardItemResolver.items(for: CardContent(id: id, type: .reversible, front: "a", back: "b"))
        #expect(Set(items.map(\.id)).count == 2)
        #expect(items[0].id == "\(id.uuidString)-fwd")
        #expect(items[1].id == "\(id.uuidString)-rev")
    }
}
