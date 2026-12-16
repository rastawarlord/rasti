//
//  NoteImport.swift
//  Rasti
//
//  Turns files from other note apps into journal notes. Supported:
//  - Plain text (.txt) and Markdown (.md, .markdown): one note per file.
//    A first line starting with "# " becomes the title.
//  - HTML (.html, .htm): one note per file, converted to plain text.
//  - Evernote (.enex): one note per <note> in the export. Notebook names are not in the file.
//  - Google Keep Takeout (.json): one note per file. Trashed notes are skipped.
//    The first label becomes the folder. Checklist items become "[ ]" / "[x]" lines.
//  Everything is kept as plain text, so no formatting from the source is lost
//  beyond what plain text can hold.
//

import Compression
import Foundation
import PDFKit
import UniformTypeIdentifiers

enum NoteImport {
    /// File types the importer's picker accepts.
    static let contentTypes: [UTType] = {
        var types: [UTType] = [.plainText, .html, .json, .pdf, .rtf]
        for ext in ["md", "markdown", "docx", "enex"] {
            if let type = UTType(filenameExtension: ext) { types.append(type) }
        }
        return types
    }()

    struct Result {
        var entries: [JournalEntry] = []
        var skipped: [String] = []
    }

    /// Parses one file's bytes into notes. Files that cannot be read are reported in `skipped`.
    static func parse(_ data: Data, filename: String, now: Date = Date()) -> Result {
        let ext = (filename as NSString).pathExtension.lowercased()
        let base = (filename as NSString).deletingPathExtension
        var result = Result()

        switch ext {
        case "txt", "md", "markdown", "text":
            guard let raw = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                result.skipped.append(filename)
                return result
            }
            result.entries.append(markdownOrText(raw, fallbackTitle: base, date: now))

        case "pdf":
            // PDFKit reads the text layer. A scanned PDF with no text is skipped.
            guard let pdf = PDFDocument(data: data),
                  let text = pdf.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
                result.skipped.append(filename)
                return result
            }
            result.entries.append(JournalEntry(id: UUID(), createdAt: now, updatedAt: now,
                                               text: text, title: base))

        case "docx", "rtf":
            guard let plain = officeToText(data, ext: ext) else {
                result.skipped.append(filename)
                return result
            }
            result.entries.append(JournalEntry(id: UUID(), createdAt: now, updatedAt: now,
                                               text: plain, title: base))

        case "enex":
            let notes = EvernoteImport.parse(data, now: now)
            if notes.isEmpty {
                result.skipped.append(filename)
            } else {
                result.entries.append(contentsOf: notes)
            }

        case "html", "htm":
            guard let plain = htmlToText(data) else {
                result.skipped.append(filename)
                return result
            }
            result.entries.append(JournalEntry(id: UUID(), createdAt: now, updatedAt: now,
                                               text: plain.body, title: plain.title ?? base))

        case "json":
            // Google Keep Takeout. Other JSON is not a note and is skipped.
            guard let notes = try? JSONDecoder().decode(KeepNote.self, from: data) else {
                result.skipped.append(filename)
                return result
            }
            if notes.isTrashed == true { return result }
            let created = notes.createdTimestampUsec.map { Date(timeIntervalSince1970: $0 / 1_000_000) } ?? now
            let updated = notes.userEditedTimestampUsec.map { Date(timeIntervalSince1970: $0 / 1_000_000) } ?? created
            let body = keepBody(notes)
            result.entries.append(JournalEntry(
                id: UUID(), createdAt: created, updatedAt: updated, text: body,
                title: notes.title?.isEmpty == false ? notes.title : nil,
                folder: notes.labels?.first?.name ?? ""
            ))

        default:
            result.skipped.append(filename)
        }
        return result
    }

    // MARK: - Plain text and Markdown

    private static func markdownOrText(_ raw: String, fallbackTitle: String, date: Date) -> JournalEntry {
        let text = raw.replacingOccurrences(of: "\r\n", with: "\n")
        var lines = text.components(separatedBy: "\n")
        var title: String?
        if let first = lines.first, first.hasPrefix("# ") {
            title = String(first.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            lines.removeFirst()
        }
        let body = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return JournalEntry(id: UUID(), createdAt: date, updatedAt: date, text: body,
                            title: title?.isEmpty == false ? title : fallbackTitle)
    }

    // MARK: - HTML

    static func htmlToText(_ data: Data) -> (title: String?, body: String)? {
        guard let attributed = try? NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.html,
                      .characterEncoding: String.Encoding.utf8.rawValue],
            documentAttributes: nil
        ) else { return nil }
        let plain = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        // Use the first non-empty line as the title when the page has no <title>.
        let firstLine = plain.components(separatedBy: .newlines).first ?? ""
        return (firstLine.isEmpty ? nil : firstLine, plain)
    }

    // MARK: - Word and RTF

    private static func officeToText(_ data: Data, ext: String) -> String? {
        if ext == "docx" { return docxText(data) }
        // Older .doc files are not readable on iPhone; RTF is.
        guard ext == "rtf",
              let attributed = try? NSAttributedString(
                data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil
              ) else { return nil }
        let plain = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.isEmpty ? nil : plain
    }

    /// A .docx file is a ZIP. Its text is in word/document.xml, so read that entry and strip the XML.
    private static func docxText(_ data: Data) -> String? {
        guard let xml = zipEntry(named: "word/document.xml", in: data),
              let string = String(data: xml, encoding: .utf8) else { return nil }
        var text = string.replacingOccurrences(of: "</w:p>", with: "\n")
            .replacingOccurrences(of: "<w:tab/>", with: "\t")
            .replacingOccurrences(of: "<w:br/>", with: "\n")
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
        let plain = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.isEmpty ? nil : plain
    }

    /// Reads one entry from a ZIP archive using its central directory.
    private static func zipEntry(named wanted: String, in data: Data) -> Data? {
        func u16(_ at: Int) -> Int { Int(data[at]) | Int(data[at + 1]) << 8 }
        func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
        let bytes = [UInt8](data)
        guard bytes.count > 22 else { return nil }
        // Find the end-of-central-directory record near the end of the file.
        guard let eocd = stride(from: bytes.count - 22, through: max(0, bytes.count - 65_557), by: -1)
            .first(where: { bytes[$0] == 0x50 && bytes[$0 + 1] == 0x4B && bytes[$0 + 2] == 5 && bytes[$0 + 3] == 6 })
        else { return nil }
        var pos = u32(eocd + 16)
        let count = u16(eocd + 10)
        for _ in 0..<count {
            guard pos + 46 <= bytes.count, u32(pos) == 0x02014B50 else { return nil }
            let method = u16(pos + 10)
            let compressedSize = u32(pos + 20)
            let uncompressedSize = u32(pos + 24)
            let nameLength = u16(pos + 28), extraLength = u16(pos + 30), commentLength = u16(pos + 32)
            let localOffset = u32(pos + 42)
            let name = String(decoding: bytes[(pos + 46)..<(pos + 46 + nameLength)], as: UTF8.self)
            pos += 46 + nameLength + extraLength + commentLength
            guard name == wanted else { continue }
            // The local header has its own name and extra lengths; the data follows them.
            let dataStart = localOffset + 30 + u16(localOffset + 26) + u16(localOffset + 28)
            guard dataStart + compressedSize <= bytes.count else { return nil }
            let chunk = Data(bytes[dataStart..<(dataStart + compressedSize)])
            if method == 0 { return chunk }
            guard method == 8 else { return nil }
            return inflate(chunk, expectedSize: uncompressedSize)
        }
        return nil
    }

    /// Raw DEFLATE decode with Apple's Compression framework (no third-party code).
    private static func inflate(_ input: Data, expectedSize: Int) -> Data? {
        var output = Data(count: expectedSize)
        let written = output.withUnsafeMutableBytes { outBuffer -> Int in
            input.withUnsafeBytes { inBuffer -> Int in
                guard let outBase = outBuffer.bindMemory(to: UInt8.self).baseAddress,
                      let inBase = inBuffer.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(outBase, expectedSize, inBase, input.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { return nil }
        return Data(output.prefix(written))
    }

    // MARK: - Google Keep

    private struct KeepNote: Decodable {
        var title: String?
        var textContent: String?
        var listContent: [Item]?
        var labels: [Label]?
        var isTrashed: Bool?
        var createdTimestampUsec: Double?
        var userEditedTimestampUsec: Double?

        struct Item: Decodable {
            var text: String?
            var isChecked: Bool?
        }

        struct Label: Decodable {
            var name: String?
        }
    }

    private static func keepBody(_ note: KeepNote) -> String {
        if let items = note.listContent, !items.isEmpty {
            return items.map { item in
                "\(item.isChecked == true ? "[x]" : "[ ]") \(item.text ?? "")"
            }.joined(separator: "\n")
        }
        return note.textContent ?? ""
    }
}

extension NoteImport {
    /// Reads the picked files and returns the notes to add. A note already present (same title and creation time) is skipped.
    static func notesToAdd(from urls: [URL], existing: [JournalEntry]) -> (fresh: [JournalEntry], summary: String) {
        var added: [JournalEntry] = []
        var skipped: [String] = []
        for url in urls {
            // Files from the Files app need their access requested before reading.
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                skipped.append(url.lastPathComponent)
                continue
            }
            let parsed = parse(data, filename: url.lastPathComponent)
            added += parsed.entries
            skipped += parsed.skipped
        }
        let fresh = added.filter { candidate in
            !existing.contains { $0.title == candidate.title && abs($0.createdAt.timeIntervalSince(candidate.createdAt)) < 1 }
        }
        let duplicates = added.count - fresh.count
        var summary = "Imported \(fresh.count) note\(fresh.count == 1 ? "" : "s")"
        if duplicates > 0 { summary += ", \(duplicates) already here" }
        if !skipped.isEmpty { summary += ". Could not read: \(skipped.joined(separator: ", "))" }
        return (fresh, summary)
    }
}
