//
//  DeckSeederTests.swift
//  RastiTests
//
//  Bundled seed decks are imported once, never duplicated, and not re-added after
//  the user deletes them.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Deck seeds")
@MainActor
struct DeckSeederTests {
    let store = TestStore()
    let now = TestClock.reference

    private func makeLedger() -> UserDefaults {
        let suite = "deck-seeder-tests-\(UUID().uuidString)"
        return UserDefaults(suiteName: suite)!
    }

    private func writeSeed(named name: String, deck: String, cards: Int) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let items = (0..<cards).map { #"{"type":"basic","front":"q\#($0)","back":"a\#($0)"}"# }.joined(separator: ",")
        let json = #"{"format":"rasti-deck","version":1,"decks":[{"name":"\#(deck)","cards":[\#(items)]}]}"#
        let url = dir.appendingPathComponent(name)
        try Data(json.utf8).write(to: url)
        return url
    }

    @Test("A seed is imported once; the second launch adds nothing")
    func importsOnce() throws {
        let ledger = makeLedger()
        let seed = try writeSeed(named: "seed-cissp-x.json", deck: "CISSP X", cards: 4)

        let first = DeckSeeder.run(into: store.context, files: [seed], ledger: ledger, now: now)
        let second = DeckSeeder.run(into: store.context, files: [seed], ledger: ledger, now: now)

        #expect(first.seedsImported == 1)
        #expect(first.cardsCreated == 4)
        #expect(second.seedsImported == 0)
        #expect(try store.context.fetchCount(FetchDescriptor<Deck>()) == 1)
        #expect(try store.context.fetchCount(FetchDescriptor<Flashcard>()) == 4)
    }

    @Test("A deck that already exists by name is not duplicated")
    func noDuplicateByName() throws {
        let ledger = makeLedger()
        let existing = Deck(name: "CISSP Y", deckDescription: "", theme: DeckTheme.default, sortOrder: 0, now: now)
        store.context.insert(existing)
        let seed = try writeSeed(named: "seed-cissp-y.json", deck: "CISSP Y", cards: 3)

        let result = DeckSeeder.run(into: store.context, files: [seed], ledger: ledger, now: now)

        #expect(result.seedsSkipped == 1)
        #expect(result.seedsImported == 0)
        #expect(try store.context.fetchCount(FetchDescriptor<Deck>()) == 1)
    }

    @Test("A seed the user deleted is not added back on the next launch")
    func deletedStaysDeleted() throws {
        let ledger = makeLedger()
        let seed = try writeSeed(named: "seed-cissp-z.json", deck: "CISSP Z", cards: 2)
        DeckSeeder.run(into: store.context, files: [seed], ledger: ledger, now: now)

        let decks = try store.context.fetch(FetchDescriptor<Deck>())
        for deck in decks { store.context.delete(deck) }
        try store.context.save()

        let again = DeckSeeder.run(into: store.context, files: [seed], ledger: ledger, now: now)
        #expect(again.seedsImported == 0)
        #expect(try store.context.fetchCount(FetchDescriptor<Deck>()) == 0)
    }

    @Test("A file that is not a Rasti deck is not imported and not marked handled")
    func badSeedNotMarked() throws {
        let ledger = makeLedger()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let bad = dir.appendingPathComponent("seed-bad.json")
        try Data(#"{"nope":1}"#.utf8).write(to: bad)

        let result = DeckSeeder.run(into: store.context, files: [bad], ledger: ledger, now: now)

        #expect(result == DeckSeedResult())
        #expect(ledger.stringArray(forKey: DeckSeeder.ledgerKey) == nil)
        #expect(try store.context.fetchCount(FetchDescriptor<Deck>()) == 0)
    }

    @Test("The app bundle ships no deck files")
    func noBundledDecks() {
        #expect(DeckSeeder.bundledSeedFiles().isEmpty)
        #expect(Bundle.main.url(forResource: "claude-code-slash-commands", withExtension: "json") == nil)
    }

    @Test("A launch with no bundled seeds keeps existing decks untouched")
    func launchKeepsExistingDecks() throws {
        // Stands in for decks already on a device from an earlier install or import.
        let existing = Deck(name: "Kept Deck", deckDescription: "", theme: DeckTheme.default, sortOrder: 0, now: now)
        store.context.insert(existing)
        try store.context.save()
        let ledger = makeLedger()

        // The same calls RastiApp makes on every launch, with no bundled seeds.
        let seed = DeckSeeder.run(into: store.context, files: [], ledger: ledger, now: now)
        let emptyDocs = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: emptyDocs, withIntermediateDirectories: true)
        let auto = DeckAutoImport.run(into: store.context, documents: emptyDocs, now: now)

        #expect(seed == DeckSeedResult())
        #expect(auto.decksCreated == 0)
        let decks = try store.context.fetch(FetchDescriptor<Deck>())
        #expect(decks.map(\.name) == ["Kept Deck"])
        #expect(ledger.stringArray(forKey: DeckSeeder.ledgerKey) == nil)
    }
}
