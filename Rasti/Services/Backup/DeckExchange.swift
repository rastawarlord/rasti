//
//  DeckExchange.swift
//  Rasti
//
//  JSON import and export of deck CONTENT (decks and cards). Study history is
//  not included: imported cards start as new. Import only ever adds decks, it
//  never overwrites or deletes existing ones.
//

import Foundation
import SwiftData

struct DeckFile: Codable, Sendable {
    var format: String = DeckExchange.formatName
    var version: Int = 1
    var decks: [DeckDTO]
}

struct DeckDTO: Codable, Sendable {
    var name: String
    var description: String?
    var accentHex: String?
    var badgeHex: String?
    var surfaceStyle: String?
    var cards: [CardDTO]
}

struct CardDTO: Codable, Sendable {
    var type: CardType?
    var front: String
    var back: String?
    var hint: String?
    var notes: String?
    var tags: [String]?
    var distractors: [String]?
}

struct ImportReport: Equatable, Sendable {
    var decksCreated = 0
    var cardsCreated = 0
    var cardsSkipped = 0
}

enum DeckExchangeError: LocalizedError {
    case tooLarge
    case notADeckFile
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .tooLarge: "That file is too large to import (limit 5 MB)."
        case .notADeckFile: "That file is not a Rasti deck file."
        case .unreadable(let detail): "The file could not be read: \(detail)"
        }
    }
}

enum DeckExchange {
    static let formatName = "rasti-deck"
    static let maxBytes = 5_000_000
    static let maxCards = 10_000

    static func export(decks: [Deck]) throws -> Data {
        let file = DeckFile(decks: decks.map { deck in
            DeckDTO(
                name: deck.name,
                description: deck.deckDescription.isEmpty ? nil : deck.deckDescription,
                accentHex: deck.themeAccentHex,
                badgeHex: deck.themeBadgeHex,
                surfaceStyle: deck.themeSurfaceStyleRaw,
                cards: deck.allCards.sorted { $0.createdAt < $1.createdAt }.map { card in
                    CardDTO(type: card.cardType, front: card.front, back: card.back.isEmpty ? nil : card.back,
                            hint: card.hint.isEmpty ? nil : card.hint,
                            notes: card.notes.isEmpty ? nil : card.notes,
                            tags: card.tags.isEmpty ? nil : card.tags,
                            distractors: card.customDistractors.isEmpty ? nil : card.customDistractors)
                }
            )
        })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    @discardableResult
    static func importDecks(from data: Data, into context: ModelContext,
                            startingEase: Double = SchedulerSettings.default.startingEase,
                            now: Date = .now) throws -> ImportReport {
        guard data.count <= maxBytes else { throw DeckExchangeError.tooLarge }
        let file: DeckFile
        do {
            file = try JSONDecoder().decode(DeckFile.self, from: data)
        } catch {
            throw DeckExchangeError.unreadable(error.localizedDescription)
        }
        guard file.format == formatName, file.version == 1 else { throw DeckExchangeError.notADeckFile }

        var report = ImportReport()
        let existing = (try? context.fetchCount(FetchDescriptor<Deck>())) ?? 0
        for (position, dto) in file.decks.enumerated() {
            let name = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let theme = DeckTheme(accentHex: dto.accentHex ?? DeckTheme.default.accentHex,
                                  badgeHex: dto.badgeHex ?? DeckTheme.default.badgeHex,
                                  surfaceStyle: DeckSurfaceStyle(rawValue: dto.surfaceStyle ?? "") ?? .standard)
            let deck = Deck(name: name, deckDescription: dto.description ?? "", theme: theme,
                            sortOrder: existing + position, now: now)
            context.insert(deck)
            report.decksCreated += 1

            for cardDTO in dto.cards {
                guard report.cardsCreated < maxCards, let card = makeCard(cardDTO, now: now) else {
                    report.cardsSkipped += 1
                    continue
                }
                context.insert(card)
                card.deck = deck
                card.syncScheduleStates(in: context, startingEase: startingEase, now: now)
                report.cardsCreated += 1
            }
        }
        try context.save()
        return report
    }

    /// Returns nil for a card that could never be studied.
    static func makeCard(_ dto: CardDTO, now: Date) -> Flashcard? {
        let type = dto.type ?? .reversible
        let front = dto.front.trimmingCharacters(in: .whitespacesAndNewlines)
        let back = (dto.back ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !front.isEmpty else { return nil }
        switch type {
        case .cloze: guard !ClozeParser.ordinals(in: front).isEmpty else { return nil }
        default: guard !back.isEmpty else { return nil }
        }
        let distractors = (dto.distractors ?? []).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return Flashcard(type: type, front: front, back: back, hint: dto.hint ?? "", notes: dto.notes ?? "",
                         tags: dto.tags ?? [], customDistractors: distractors,
                         usesAutoDistractors: true, now: now)
    }
}
