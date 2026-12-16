//
//  Deck.swift
//  Rasti
//
//  A named collection of flashcards with its own colour theme.
//
//  CloudKit rules applied (see docs/M1-Setup-and-Architecture.md §3):
//  * every stored property has a default value or is optional;
//  * the `cards` relationship is optional and declares its inverse;
//  * no `@Attribute(.unique)` — `id` is a plain UUID that we keep unique by
//    construction, not by a database constraint CloudKit cannot enforce.
//

import Foundation
import SwiftData

@Model
final class Deck {
    /// Stable identity that survives export/import and appears in
    /// `ReviewLog.deckID`. SwiftData's own `persistentModelID` is store-local
    /// and changes on re-import, so it cannot be used in backups.
    var id: UUID = UUID()

    var name: String = ""
    /// Named `deckDescription` because `description` collides with
    /// `CustomStringConvertible` conventions.
    var deckDescription: String = ""

    var createdAt: Date = Date.now
    /// Bumped on every user edit; used for "recently edited" sorting and as a
    /// tie-breaker when the JSON importer meets the same deck twice.
    var modifiedAt: Date = Date.now

    /// Manual ordering in the deck list. Gaps are fine; we sort, not index.
    var sortOrder: Int = 0
    /// Archived decks are hidden from study but keep their history.
    var isArchived: Bool = false

    // MARK: Theme (flattened, see DeckTheme.swift)

    // Literal defaults (mirroring `DeckTheme.default`) keep the generated
    // CloudKit schema simple and independent of other files.
    var themeAccentHex: String = "#0A84FF"
    var themeBadgeHex: String = "#FF9F0A"
    var themeSurfaceStyleRaw: String = "standard"

    // MARK: Relationships

    /// Deleting a deck deletes its cards (and, through `Flashcard`, their
    /// schedule states). Review logs survive; see `ReviewLog`.
    @Relationship(deleteRule: .cascade, inverse: \Flashcard.deck)
    var cards: [Flashcard]? = []

    init(
        name: String,
        deckDescription: String = "",
        theme: DeckTheme = .default,
        sortOrder: Int = 0,
        now: Date = .now
    ) {
        self.id = UUID()
        self.name = name
        self.deckDescription = deckDescription
        self.sortOrder = sortOrder
        self.createdAt = now
        self.modifiedAt = now
        self.themeAccentHex = theme.accentHex
        self.themeBadgeHex = theme.badgeHex
        self.themeSurfaceStyleRaw = theme.surfaceStyle.rawValue
    }
}

// MARK: - Typed accessors

extension Deck {
    /// Typed view over the three flat theme columns. Invalid stored values
    /// (for example written by a future version) fall back to defaults.
    var theme: DeckTheme {
        get {
            DeckTheme(
                accentHex: themeAccentHex,
                badgeHex: themeBadgeHex,
                surfaceStyle: DeckSurfaceStyle(rawValue: themeSurfaceStyleRaw) ?? .standard
            )
        }
        set {
            themeAccentHex = newValue.accentHex
            themeBadgeHex = newValue.badgeHex
            themeSurfaceStyleRaw = newValue.surfaceStyle.rawValue
        }
    }

    /// Non-optional convenience for views. CloudKit forces the stored
    /// relationship to be optional; callers should not have to care.
    var allCards: [Flashcard] { cards ?? [] }

    func touch(_ now: Date = .now) {
        modifiedAt = now
    }
}
