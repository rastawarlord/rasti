//
//  ImportRoutingTests.swift
//  RastiTests
//

import Foundation
import Testing
@testable import Rasti

struct ImportRoutingTests {
    private let enex = Data("""
    <?xml version="1.0" encoding="UTF-8"?>
    <en-export><note><title>Trip</title><content><![CDATA[<en-note><div>Pack bags</div></en-note>]]></content><created>20240101T080000Z</created></note></en-export>
    """.utf8)

    @Test("A .enex file is routed to the Evernote importer and gives one note")
    func enexRouted() {
        let result = NoteImport.parse(enex, filename: "Evernote export.enex")
        #expect(result.skipped.isEmpty)
        #expect(result.entries.count == 1)
        #expect(result.entries.first?.title == "Trip")
    }

    @Test("A .enex file with no notes is reported as skipped")
    func enexEmptySkipped() {
        let empty = Data("<en-export></en-export>".utf8)
        let result = NoteImport.parse(empty, filename: "empty.enex")
        #expect(result.entries.isEmpty)
        #expect(result.skipped == ["empty.enex"])
    }

    @Test("The picker accepts .enex files")
    func enexInPicker() {
        #expect(NoteImport.contentTypes.contains { $0.preferredFilenameExtension == "enex" || $0.conforms(to: .xml) || $0.identifier.contains("enex") })
    }

    @Test("Feedback links open a new issue on the public rastawarlord/rasti repository")
    func feedbackLink() throws {
        #expect(HowToUseView.feedbackRepo == "rastawarlord/rasti")
        let url = try #require(HowToUseView.newIssueURL(title: "[Bug] "))
        #expect(url.host == "github.com")
        #expect(url.path == "/rastawarlord/rasti/issues/new")
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.first { $0.name == "title" }?.value == "[Bug] ")
    }
}
