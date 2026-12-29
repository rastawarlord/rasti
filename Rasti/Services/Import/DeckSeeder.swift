//
//  DeckSeeder.swift
//  Rasti
//
//  Keeps bundled decks on the device through updates and reinstalls.
//
//  The app ships deck files named `seed-*.json`. On launch, any seed that has
//  not been handled yet is imported, so a fresh install (or a reinstall after
//  an uninstall, which clears the app's data) gets its decks back without a
//  manual reload.
//
//  Rules:
//  - A seed is handled once. Its file name is recorded in UserDefaults. After
//    that, deleting the deck in Rasti is respected: the seed is not re-added.
//    (A reinstall clears UserDefaults too, so the decks come back then.)
//  - If a deck with the same name already exists (for example, a deck that
//    was imported by hand), the seed is marked handled and nothing is added.
//    No duplicates.
//  - Import only ever adds decks (DeckExchange.importDecks). Existing decks
//    and study history are never changed.
//

import Foundation
import SwiftData

struct DeckSeedResult: Equatable, Sendable {
    var seedsImported = 0
    var seedsSkipped = 0
    var cardsCreated = 0
}

enum DeckSeeder {
    static let ledgerKey = "rasti.handledDeckSeeds.v1"
    static let filePrefix = "seed-"

    /// The seed files shipped inside the app bundle, sorted by name.
    static func bundledSeedFiles(bundle: Bundle = .main) -> [URL] {
        let urls = bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return urls
            .filter { $0.lastPathComponent.hasPrefix(filePrefix) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Deck names inside one deck file, or nil if the file is not a Rasti deck file.
    static func deckNames(in data: Data) -> [String]? {
        guard let file = try? JSONDecoder().decode(DeckFile.self, from: data),
              file.format == DeckExchange.formatName, file.version == 1 else { return nil }
        return file.decks.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    @MainActor
    @discardableResult
    static func run(
        into context: ModelContext,
        files: [URL] = bundledSeedFiles(),
        ledger: UserDefaults = .standard,
        now: Date = .now
    ) -> DeckSeedResult {
        var result = DeckSeedResult()
        var handled = Set(ledger.stringArray(forKey: ledgerKey) ?? [])
        let existingNames = Set((try? context.fetch(FetchDescriptor<Deck>()))?.map(\.name) ?? [])

        for file in files {
            let key = file.lastPathComponent
            guard !handled.contains(key) else { continue }
            guard let data = try? Data(contentsOf: file), let names = deckNames(in: data) else {
                // Unreadable seed: leave it unmarked so it is tried again on a later launch.
                continue
            }

            if names.contains(where: { existingNames.contains($0) }) {
                // A deck with this name is already here: do not duplicate it.
                result.seedsSkipped += 1
            } else if let report = try? DeckExchange.importDecks(from: data, into: context, now: now) {
                result.seedsImported += 1
                result.cardsCreated += report.cardsCreated
            } else {
                continue
            }
            handled.insert(key)
            ledger.set(Array(handled).sorted(), forKey: ledgerKey)
        }
        return result
    }
}
