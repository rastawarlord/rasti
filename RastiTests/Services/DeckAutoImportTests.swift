//
//  DeckAutoImportTests.swift
//  RastiTests
//
//  Deck files dropped into Documents are imported once, then moved out so a
//  second launch does not import them again. Bad files go to Failed.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Deck auto-import")
@MainActor
struct DeckAutoImportTests {
    let store = TestStore()
    let now = TestClock.reference

    private func makeDocuments() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func deckJSON(name: String, cards: Int) -> Data {
        let items = (0..<cards).map { #"{"type":"basic","front":"q\#($0)","back":"a\#($0)"}"# }.joined(separator: ",")
        return Data(#"{"format":"rasti-deck","version":1,"decks":[{"name":"\#(name)","cards":[\#(items)]}]}"#.utf8)
    }

    @Test("A deck file in Documents is imported and moved to Imported")
    func importsAndMoves() throws {
        let docs = try makeDocuments()
        try deckJSON(name: "CISSP 2", cards: 3).write(to: docs.appendingPathComponent("02-asset-security.json"))

        let result = DeckAutoImport.run(into: store.context, documents: docs, now: now)

        #expect(result.filesImported == 1)
        #expect(result.cardsCreated == 3)
        #expect(try store.context.fetchCount(FetchDescriptor<Flashcard>()) == 3)
        #expect(!FileManager.default.fileExists(atPath: docs.appendingPathComponent("02-asset-security.json").path))
        #expect(FileManager.default.fileExists(atPath: docs.appendingPathComponent("Imported/02-asset-security.json").path))
    }

    @Test("A second run does not import the same file again")
    func noDoubleImport() throws {
        let docs = try makeDocuments()
        try deckJSON(name: "CISSP 3", cards: 2).write(to: docs.appendingPathComponent("03.json"))

        DeckAutoImport.run(into: store.context, documents: docs, now: now)
        let second = DeckAutoImport.run(into: store.context, documents: docs, now: now)

        #expect(second.filesImported == 0)
        #expect(try store.context.fetchCount(FetchDescriptor<Flashcard>()) == 2)
        #expect(try store.context.fetchCount(FetchDescriptor<Deck>()) == 1)
    }

    @Test("A file that is not a Rasti deck is moved to Failed and not retried")
    func badFileFails() throws {
        let docs = try makeDocuments()
        try Data(#"{"hello":"world"}"#.utf8).write(to: docs.appendingPathComponent("notes.json"))

        let result = DeckAutoImport.run(into: store.context, documents: docs, now: now)

        #expect(result.filesImported == 0)
        #expect(result.filesFailed == 1)
        #expect(FileManager.default.fileExists(atPath: docs.appendingPathComponent("Failed/notes.json").path))
        #expect(try store.context.fetchCount(FetchDescriptor<Deck>()) == 0)
    }

    @Test("Non-JSON files and folders are left alone")
    func ignoresOtherFiles() throws {
        let docs = try makeDocuments()
        try Data("hi".utf8).write(to: docs.appendingPathComponent("readme.txt"))
        let result = DeckAutoImport.run(into: store.context, documents: docs, now: now)
        #expect(result == DeckAutoImportResult())
        #expect(FileManager.default.fileExists(atPath: docs.appendingPathComponent("readme.txt").path))
    }
}
