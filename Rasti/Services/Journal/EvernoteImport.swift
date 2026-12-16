//
//  EvernoteImport.swift
//  Rasti
//
//  Reads an Evernote export (.enex). Each <note> becomes one journal note.
//  The title, creation date and body are kept. The body is ENML (HTML-like),
//  which is converted to plain text. Notebook names are not in a .enex file,
//  so imported notes have no folder.
//

import Foundation

enum EvernoteImport {
    private struct RawNote {
        var title = ""
        var content = ""
        var created = ""
    }

    static func parse(_ data: Data, now: Date = Date()) -> [JournalEntry] {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse() else { return [] }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"

        return reader.notes.map { raw in
            let date = formatter.date(from: raw.created) ?? now
            let body = NoteImport.htmlToText(Data(raw.content.utf8))?.body ?? raw.content
            let title = raw.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return JournalEntry(id: UUID(), createdAt: date, updatedAt: date,
                                text: body, title: title.isEmpty ? nil : title)
        }
    }

    private final class Reader: NSObject, XMLParserDelegate {
        var notes: [RawNote] = []
        private var current: RawNote?
        private var field: String?
        private var buffer = ""

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?,
                    attributes attributeDict: [String: String] = [:]) {
            switch elementName {
            case "note":
                current = RawNote()
            case "title", "content", "created":
                if current != nil {
                    field = elementName
                    buffer = ""
                }
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if field != nil { buffer += string }
        }

        func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
            if field != nil, let text = String(data: CDATABlock, encoding: .utf8) { buffer += text }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?) {
            switch elementName {
            case "title":
                current?.title = buffer
                field = nil
            case "content":
                current?.content = buffer
                field = nil
            case "created":
                current?.created = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                field = nil
            case "note":
                if let note = current { notes.append(note) }
                current = nil
            default:
                break
            }
        }
    }
}
