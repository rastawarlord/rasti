//
//  NoteImportTests.swift
//  RastiTests
//
//  Checks the note importer: Markdown and text titles, Word (.docx) text
//  extraction from a real ZIP, and Google Keep JSON.
//

import Foundation
import Testing
@testable import Rasti

struct NoteImportTests {
    @Test("A Markdown file with a # heading becomes a titled note")
    func markdownTitle() {
        let data = Data("# Shopping\nmilk\neggs".utf8)
        let result = NoteImport.parse(data, filename: "list.md", now: Date(timeIntervalSince1970: 0))
        #expect(result.entries.count == 1)
        #expect(result.entries[0].title == "Shopping")
        #expect(result.entries[0].text == "milk\neggs")
    }

    @Test("A Word file's text is read from its ZIP")
    func docxText() {
        // sample.docx: one ZIP entry, word/document.xml, deflated. Two paragraphs,
        // the first containing "Hello &amp; welcome".
        let base64 = "UEsDBBQAAAAIAK6Uj10j4JaMbQAAAKsAAAARAAAAd29yZC9kb2N1bWVudC54bWyzsa/IzVEoSy0qzszPs1Uy1DNQsrezKbdKyU8uzU3NK1EASucVW5XbKlUogcST8lMqQXQBiCgCESV2Hqk5OfkKaom5BdYK5ak5yfm5qTb6IAkQWQQmC9D1BKcm5+elKORk5mFTqw+zSB/hEjsAUEsBAhQDFAAAAAgArpSPXSPgloxtAAAAqwAAABEAAAAAAAAAAAAAAIABAAAAAHdvcmQvZG9jdW1lbnQueG1sUEsFBgAAAAABAAEAPwAAAJwAAAAAAA=="
        let data = Data(base64Encoded: base64)!
        let result = NoteImport.parse(data, filename: "letter.docx", now: Date(timeIntervalSince1970: 0))
        #expect(result.skipped.isEmpty)
        #expect(result.entries.first?.text == "Hello & welcome\nSecond line")
    }

    @Test("A Google Keep JSON note keeps its title, checklist and folder, and skips trashed notes")
    func keepJSON() {
        let json = """
        {"title":"Groceries","listContent":[{"text":"milk","isChecked":true},{"text":"eggs","isChecked":false}],
         "labels":[{"name":"Home"}],"createdTimestampUsec":1000000000000,"isTrashed":false}
        """
        let result = NoteImport.parse(Data(json.utf8), filename: "Groceries.json")
        #expect(result.entries.count == 1)
        #expect(result.entries[0].title == "Groceries")
        #expect(result.entries[0].folder == "Home")
        #expect(result.entries[0].text == "[x] milk\n[ ] eggs")

        let trashed = #"{"title":"Old","textContent":"x","isTrashed":true}"#
        #expect(NoteImport.parse(Data(trashed.utf8), filename: "Old.json").entries.isEmpty)
    }

    @Test("An unsupported file is reported as skipped")
    func unsupported() {
        let result = NoteImport.parse(Data([0x00, 0x01]), filename: "photo.jpg")
        #expect(result.entries.isEmpty)
        #expect(result.skipped == ["photo.jpg"])
    }
}
