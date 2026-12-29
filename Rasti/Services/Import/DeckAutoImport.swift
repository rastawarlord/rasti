//
//  DeckAutoImport.swift
//  Rasti
//
//  Imports deck JSON files that were copied into the app's Documents folder
//  (through the Files app, or over the cable with devicectl). Runs on launch
//  and when the app becomes active.
//
//  Safety rules:
//  - Each file is MOVED into Documents/Imported before it is read. Once it has
//    moved, it can never be picked up again, so nothing is imported twice.
//    A crash after the move loses the import, but it is never duplicated.
//  - A file that cannot be read or is not a Rasti deck file is moved to
//    Documents/Failed, so it is not retried on every launch.
//  - Import only ever adds decks (DeckExchange.importDecks). Existing decks
//    and study history are never changed.
//

import Foundation
import SwiftData

struct DeckAutoImportResult: Equatable, Sendable {
    var filesImported = 0
    var filesFailed = 0
    var decksCreated = 0
    var cardsCreated = 0
}

enum DeckAutoImport {
    static let importedFolder = "Imported"
    static let failedFolder = "Failed"

    /// The app's Documents folder, or nil if it cannot be found.
    static func documentsURL(fileManager: FileManager = .default) -> URL? {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    /// Deck JSON files waiting directly in `folder` (not in its subfolders), sorted by name.
    static func pendingDeckFiles(in folder: URL, fileManager: FileManager = .default) -> [URL] {
        let items = (try? fileManager.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]
        )) ?? []
        return items
            .filter { $0.pathExtension.lowercased() == "json" }
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Imports every pending deck file in `documents`, then moves each one out of the way.
    @MainActor
    @discardableResult
    static func run(
        into context: ModelContext,
        documents: URL? = documentsURL(),
        now: Date = .now,
        fileManager: FileManager = .default
    ) -> DeckAutoImportResult {
        var result = DeckAutoImportResult()
        guard let documents else { return result }
        let pending = pendingDeckFiles(in: documents, fileManager: fileManager)
        guard !pending.isEmpty else { return result }

        let importedDir = documents.appendingPathComponent(importedFolder, isDirectory: true)
        let failedDir = documents.appendingPathComponent(failedFolder, isDirectory: true)
        try? fileManager.createDirectory(at: importedDir, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: failedDir, withIntermediateDirectories: true)

        for file in pending {
            // 1. Move first, so the file cannot be picked up again.
            let destinationDir = importedDir
            guard let moved = uniqueDestination(for: file, in: destinationDir, fileManager: fileManager) else {
                result.filesFailed += 1
                continue
            }
            do {
                try fileManager.moveItem(at: file, to: moved)
            } catch {
                // Could not move: leave it in place and skip it, so it is never imported twice.
                result.filesFailed += 1
                continue
            }

            // 2. Import from the moved copy.
            do {
                let data = try Data(contentsOf: moved)
                let report = try DeckExchange.importDecks(from: data, into: context, now: now)
                result.filesImported += 1
                result.decksCreated += report.decksCreated
                result.cardsCreated += report.cardsCreated
            } catch {
                result.filesFailed += 1
                if let failed = uniqueDestination(for: moved, in: failedDir, fileManager: fileManager) {
                    try? fileManager.moveItem(at: moved, to: failed)
                }
            }
        }
        return result
    }

    /// A destination URL in `folder` that does not already exist. Adds a timestamp if needed.
    static func uniqueDestination(for file: URL, in folder: URL, fileManager: FileManager) -> URL? {
        let candidate = folder.appendingPathComponent(file.lastPathComponent)
        guard fileManager.fileExists(atPath: candidate.path) else { return candidate }
        let stamp = Int(Date.now.timeIntervalSince1970 * 1000)
        let stem = file.deletingPathExtension().lastPathComponent
        return folder.appendingPathComponent("\(stem)-\(stamp).json")
    }
}
