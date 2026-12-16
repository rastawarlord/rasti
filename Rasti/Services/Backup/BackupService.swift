//
//  BackupService.swift
//  Rasti
//
//  One backup run: decks, notes and voice recordings to the GitHub repo.
//  Used by the Back up button and by the scheduled background task.
//

import Foundation
import SwiftData

enum BackupService {
    static let scheduleKey = "github.schedule"
    static let taskID = "com.rastawarlord.rasti.backup"

    struct Result {
        let decks: Int
        let notes: Int
        let skippedAudio: Int
    }

    /// Takes already-exported deck data, so no SwiftData objects cross into the upload.
    static func runBackup(deckData: Data, deckCount: Int, owner: String, repo: String,
                          token: String, stamp: String) async throws -> Result {
        let backup = GitHubBackup(owner: owner, repo: repo)
        try await backup.upload(deckData, token: token, message: "Rasti backup \(stamp)")

        let entries = JournalStore.load()
        let notesData = try JSONEncoder.iso.encode(entries)
        let notesBackup = GitHubBackup(owner: owner, repo: repo, path: "notes/rasti-notes.json")
        try await notesBackup.upload(notesData, token: token, message: "Rasti notes backup \(stamp)")

        var skipped = 0
        for entry in entries where !entry.audioFileName.isEmpty {
            guard let audio = try? Data(contentsOf: VoiceNoteFiles.url(for: entry.audioFileName)) else { continue }
            // The Contents API takes files up to about 1 MB.
            guard audio.count <= 1_000_000 else { skipped += 1; continue }
            let audioBackup = GitHubBackup(owner: owner, repo: repo,
                                           path: "notes/audio/\(entry.audioFileName)")
            try await audioBackup.upload(audio, token: token, message: "Rasti voice note \(stamp)")
        }
        return Result(decks: deckCount, notes: entries.count, skippedAudio: skipped)
    }
}

extension JSONEncoder {
    static let iso: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
}
