//
//  ImportGuideTests.swift
//  RastiTests
//

import Foundation
import Testing
@testable import Rasti

struct ImportGuideTests {
    @Test("Every source has steps, a Rasti path and at least one limit")
    func everySourceComplete() {
        for source in ImportSource.allCases {
            #expect(!source.steps.isEmpty, "\(source) has no steps")
            #expect(!source.rastiPath.isEmpty)
            #expect(!source.limits.isEmpty, "\(source) has no limits")
            #expect(!source.appName.isEmpty)
        }
    }

    @Test("Instructions differ by app: no two sources share the same steps")
    func stepsDifferBySource() {
        let all = ImportSource.allCases.map(\.steps)
        #expect(Set(all.map { $0.joined(separator: "|") }).count == all.count)
    }

    @Test("Deck sources point at the Decks More menu, note sources at the note list")
    func destinationsMatchPaths() {
        for source in ImportSource.forDecks { #expect(source.rastiPath.hasPrefix("Decks")) }
        for source in ImportSource.forNotes { #expect(source.rastiPath.hasPrefix("Notes")) }
        #expect(ImportSource.forDecks.count + ImportSource.forNotes.count == ImportSource.allCases.count)
    }

    @Test("Each source's last step names the Rasti button to use")
    func lastStepNamesRastiPath() {
        for source in ImportSource.allCases where source != .tabFile {
            #expect(source.steps.contains { $0.contains(source.rastiPath) }, "\(source)")
        }
        #expect(ImportSource.tabFile.steps.contains { $0.contains(ImportSource.tabFile.rastiPath) })
    }

    @Test("App-specific facts: Quizlet is paste-only, Anki warns about .apkg, Evernote needs desktop")
    func appSpecificFacts() {
        #expect(ImportSource.quizlet.fileExtensions.isEmpty)
        #expect(ImportSource.anki.limits.contains { $0.contains(".apkg") })
        #expect(ImportSource.anki.steps.contains { $0.contains("Notes in Plain Text") })
        #expect(ImportSource.evernote.steps.first?.contains("desktop") == true)
        #expect(ImportSource.googleKeep.steps.first?.contains("takeout.google.com") == true)
        #expect(ImportSource.tabFile.steps.contains { $0.contains("Not CSV") })
    }

    @Test("Detect by extension", arguments: [
        ("Work.enex", ImportSource.evernote),
        ("vault/Idea.md", .markdown),
        ("Notes.MARKDOWN", .markdown),
        ("cards.tsv", .tabFile),
        ("Essay.docx", .document),
        ("Scan.PDF", .document),
        ("page.htm", .document),
    ])
    func detectByExtension(filename: String, expected: ImportSource) {
        #expect(ImportSource.detect(filename: filename) == expected)
    }

    @Test("Detect .txt by content: Anki header, tab file, or plain text")
    func detectTxt() {
        #expect(ImportSource.detect(filename: "Deck.txt", head: "#separator:tab\n#html:false\nfront\tback") == .anki)
        #expect(ImportSource.detect(filename: "Deck.txt", head: "front\tback\n") == .tabFile)
        #expect(ImportSource.detect(filename: "Deck.txt", head: "Just a note") == .document)
    }

    @Test("Detect .json by content: Rasti deck, Google Keep, or unknown")
    func detectJSON() {
        #expect(ImportSource.detect(filename: "rasti-decks.json", head: #"{"format": "rasti-deck","version":1}"#) == .rastiDeck)
        #expect(ImportSource.detect(filename: "Shopping.json", head: #"{"title":"Shopping","textContent":"milk","createdTimestampUsec":1}"#) == .googleKeep)
        #expect(ImportSource.detect(filename: "other.json", head: #"{"foo":1}"#) == nil)
    }

    @Test("Files Rasti does not import are not detected")
    func detectUnknown() {
        #expect(ImportSource.detect(filename: "deck.apkg") == nil)
        #expect(ImportSource.detect(filename: "photo.jpg") == nil)
        #expect(ImportSource.detect(filename: "noext") == nil)
    }

    @Test("A Rasti deck file (the sample at the repo root) is detected as a deck file")
    func starterDeckDetected() throws {
        // The sample lives in Decks/ at the repo root. It is not shipped in the app.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Services
            .deletingLastPathComponent()   // RastiTests
            .deletingLastPathComponent()   // repo root
        let url = root.appendingPathComponent("Decks/claude-code-slash-commands.json")
        let head = String(decoding: try Data(contentsOf: url).prefix(200), as: UTF8.self)
        #expect(ImportSource.detect(filename: url.lastPathComponent, head: head) == .rastiDeck)
    }
}
