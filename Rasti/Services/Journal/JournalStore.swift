//
//  JournalStore.swift
//  Rasti
//
//  Journal notes live in one JSON file in Application Support, separate from
//  the SwiftData store, so the database schema does not change.
//

import Foundation

struct JournalEntry: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var text: String
    /// Optional title. Optional so notes saved before titles existed still load.
    var title: String? = nil
    /// Folder name. Empty means no folder.
    var folder: String = ""
    /// Card tint as hex. Empty means no tint.
    var colorHex: String = ""
    var fontSize: Double = 17
    /// Text colour as hex. Empty means the default text colour.
    var fontColorHex: String = ""
    /// "default", "serif" or "mono".
    var fontStyle: String = "default"
    /// File name inside the voice-notes folder. Empty when there is no recording.
    var audioFileName: String = ""

    enum CodingKeys: String, CodingKey {
        case id, createdAt, updatedAt, text, title, folder, colorHex, fontSize, fontColorHex, fontStyle, audioFileName
    }
}

extension JournalEntry {
    /// Saves from older builds lack some keys. A missing key takes its default here,
    /// so the whole journal still loads instead of coming back empty.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            createdAt: try c.decode(Date.self, forKey: .createdAt),
            updatedAt: try c.decode(Date.self, forKey: .updatedAt),
            text: try c.decode(String.self, forKey: .text)
        )
        title = try c.decodeIfPresent(String.self, forKey: .title)
        folder = try c.decodeIfPresent(String.self, forKey: .folder) ?? ""
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? ""
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? 17
        fontColorHex = try c.decodeIfPresent(String.self, forKey: .fontColorHex) ?? ""
        fontStyle = try c.decodeIfPresent(String.self, forKey: .fontStyle) ?? "default"
        audioFileName = try c.decodeIfPresent(String.self, forKey: .audioFileName) ?? ""
    }
}

enum JournalStore {
    static var fileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("journal.json")
    }

    static func load() -> [JournalEntry] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        do {
            return try JSONDecoder().decode([JournalEntry].self, from: data)
        } catch {
            // Keep a copy of the unreadable file, so the next save cannot erase it.
            let copy = fileURL.deletingLastPathComponent().appendingPathComponent("journal-unreadable.json")
            if !FileManager.default.fileExists(atPath: copy.path) {
                try? data.write(to: copy, options: .atomic)
            }
            return []
        }
    }

    static func save(_ entries: [JournalEntry]) throws {
        let data = try JSONEncoder().encode(entries)
        try data.write(to: fileURL, options: .atomic)
    }

    /// Lines written as "front :: back" become cards. Other lines are left alone.
    static func cardPairs(from text: String) -> [(front: String, back: String)] {
        text.components(separatedBy: .newlines).compactMap { line in
            let parts = line.components(separatedBy: "::")
            guard parts.count == 2 else { return nil }
            let front = parts[0].trimmingCharacters(in: .whitespaces)
            let back = parts[1].trimmingCharacters(in: .whitespaces)
            return front.isEmpty || back.isEmpty ? nil : (front, back)
        }
    }
}
