//
//  JournalDecodeTests.swift
//  RastiTests
//
//  An older save without the newer fields must still load, with defaults filled in.
//

import Foundation
import Testing
@testable import Rasti

struct JournalDecodeTests {
    @Test("A note saved without the newer fields still decodes, with defaults")
    func decodesOlderSave() throws {
        let json = """
        [{"id":"11111111-2222-3333-4444-555555555555",
          "createdAt":0,
          "updatedAt":0,
          "text":"Old note"}]
        """
        let entries = try JSONDecoder().decode([JournalEntry].self, from: Data(json.utf8))
        #expect(entries.count == 1)
        #expect(entries[0].text == "Old note")
        #expect(entries[0].folder == "")
        #expect(entries[0].fontSize == 17)
        #expect(entries[0].fontStyle == "default")
        #expect(entries[0].audioFileName == "")
    }

    @Test("A note round-trips through encode and decode")
    func roundTrip() throws {
        let note = JournalEntry(id: UUID(), createdAt: Date(), updatedAt: Date(), text: "Hi", folder: "Study")
        let data = try JSONEncoder().encode([note])
        let back = try JSONDecoder().decode([JournalEntry].self, from: data)
        #expect(back == [note])
    }
}
