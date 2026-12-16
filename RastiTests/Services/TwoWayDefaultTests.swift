//
//  TwoWayDefaultTests.swift
//  RastiTests
//
//  New cards default to two-way (Reversible). Existing cards and cards that
//  name their type are unchanged. Written now, run at the end of the build.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Two-way default")
@MainActor
struct TwoWayDefaultTests {
    let store = TestStore()
    let now = TestClock.reference

    @Test("An imported card with no type becomes two-way and gets two reviews")
    func importDefaultsTwoWay() throws {
        let json = #"{"format":"rasti-deck","version":1,"decks":[{"name":"D","cards":[{"front":"term","back":"definition"}]}]}"#
        _ = try DeckExchange.importDecks(from: Data(json.utf8), into: store.context, now: now)
        let card = try #require(try store.context.fetch(FetchDescriptor<Flashcard>()).first)
        #expect(card.cardType == .reversible)
        #expect(card.allScheduleStates.count == 2)
    }

    @Test("An imported card that names its type keeps that type")
    func explicitTypeKept() throws {
        let json = #"{"format":"rasti-deck","version":1,"decks":[{"name":"D","cards":[{"type":"basic","front":"q","back":"a"}]}]}"#
        _ = try DeckExchange.importDecks(from: Data(json.utf8), into: store.context, now: now)
        let card = try #require(try store.context.fetch(FetchDescriptor<Flashcard>()).first)
        #expect(card.cardType == .basic)
        #expect(card.allScheduleStates.count == 1)
    }
}
