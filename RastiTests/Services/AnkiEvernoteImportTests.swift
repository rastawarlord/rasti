//
//  AnkiEvernoteImportTests.swift
//  RastiTests
//

import Foundation
import Testing
@testable import Rasti

struct AnkiEvernoteImportTests {
    @Test("Anki plain-text export: header lines are skipped, then tab-separated cards")
    func ankiHeadersSkipped() {
        let text = "#separator:tab\n#html:false\n#notetype:Basic\napple\tA red fruit\nbanana\tA yellow fruit\n"
        #expect(AnkiImport.pairs(from: text) == [
            QuizletImport.Pair(front: "apple", back: "A red fruit"),
            QuizletImport.Pair(front: "banana", back: "A yellow fruit"),
        ])
    }

    @Test("Anki file with no header still imports its cards")
    func ankiNoHeader() {
        #expect(AnkiImport.pairs(from: "dog\tA pet\n") == [QuizletImport.Pair(front: "dog", back: "A pet")])
    }

    @Test("Evernote .enex: each note gets its title, text and creation date")
    func evernoteNotes() {
        let enex = """
        <?xml version="1.0" encoding="UTF-8"?>
        <en-export export-date="20260101T000000Z" application="Evernote" version="10">
        <note>
          <title>Shopping</title>
          <content><![CDATA[<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE en-note SYSTEM "http://xml.evernote.com/pub/enml2.dtd"><en-note><div>Milk</div><div>Eggs &amp; bread</div></en-note>]]></content>
          <created>20240315T120000Z</created>
        </note>
        <note>
          <title>Ideas</title>
          <content><![CDATA[<en-note><div>Build a deck</div></en-note>]]></content>
          <created>20240316T090000Z</created>
        </note>
        </en-export>
        """
        let entries = EvernoteImport.parse(Data(enex.utf8))
        #expect(entries.count == 2)
        #expect(entries[0].title == "Shopping")
        #expect(entries[0].text.contains("Milk"))
        #expect(entries[0].text.contains("Eggs & bread"))
        #expect(entries[1].title == "Ideas")
        #expect(entries[1].text.contains("Build a deck"))

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let parts = calendar.dateComponents([.year, .month, .day, .hour], from: entries[0].createdAt)
        #expect(parts.year == 2024 && parts.month == 3 && parts.day == 15 && parts.hour == 12)
    }

    @Test("Evernote file that is not XML yields no notes")
    func evernoteBadFile() {
        #expect(EvernoteImport.parse(Data("not xml at all".utf8)).isEmpty)
    }
}
