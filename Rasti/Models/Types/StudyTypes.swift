//
//  StudyTypes.swift
//  Rasti
//
//  Plain value types shared by every layer (Models, Engines, Services,
//  ViewModels, Views). They import only Foundation so they compile unchanged
//  on iOS, iPadOS and a future macOS target.
//
//  CloudKit note: none of these enums is stored directly in a @Model.
//  Models persist the `rawValue` (String or Int) and expose a typed computed
//  property. A raw primitive syncs as a plain CloudKit field, survives enum
//  case renames, and lets an older app version read a record written by a
//  newer one (an unknown raw value falls back to a default instead of
//  failing to decode the whole record).
//

import Foundation

// MARK: - CardType

/// The kind of note a `Flashcard` represents. Decides which
/// `CardTemplate`s (independently scheduled directions) the card owns.
///
/// "Matching" is intentionally *not* a card type: a matching board is a study
/// mode assembled from several existing basic/reversible cards, so it lives in
/// `StudyMode` instead.
enum CardType: String, CaseIterable, Codable, Sendable, Identifiable {
    case basic
    case reversible
    case cloze
    case multipleChoice

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .basic: "Basic"
        case .reversible: "Reversible (Two-Way)"
        case .cloze: "Cloze Deletion"
        case .multipleChoice: "Multiple Choice"
        }
    }

    var systemImage: String {
        switch self {
        case .basic: "rectangle.on.rectangle"
        case .reversible: "arrow.left.arrow.right"
        case .cloze: "text.badge.minus"
        case .multipleChoice: "list.bullet.circle"
        }
    }
}

// MARK: - CardTemplate

/// One independently scheduled "direction" of a note.
///
/// * `.forward`  — Front → Back (every non-cloze card has one).
/// * `.reverse`  — Back → Front (only reversible cards).
/// * `.cloze(n)` — the `{{cn::…}}` deletion group `n` of a cloze note.
///
/// Persisted as a compact string (`"fwd"`, `"rev"`, `"c3"`) in
/// `CardScheduleState.templateKey`, so one String column covers every
/// current and future template without a schema change.
enum CardTemplate: Hashable, Sendable, Comparable {
    case forward
    case reverse
    case cloze(Int)
}

extension CardTemplate: RawRepresentable, Codable {
    init?(rawValue: String) {
        switch rawValue {
        case "fwd": self = .forward
        case "rev": self = .reverse
        default:
            guard rawValue.hasPrefix("c"),
                  let ordinal = Int(rawValue.dropFirst()),
                  ordinal >= 1 else { return nil }
            self = .cloze(ordinal)
        }
    }

    var rawValue: String {
        switch self {
        case .forward: "fwd"
        case .reverse: "rev"
        case .cloze(let ordinal): "c\(ordinal)"
        }
    }

    /// Stable ordering: forward, reverse, then cloze groups ascending.
    private var sortKey: Int {
        switch self {
        case .forward: 0
        case .reverse: 1
        case .cloze(let ordinal): 1 + ordinal
        }
    }

    static func < (lhs: CardTemplate, rhs: CardTemplate) -> Bool {
        lhs.sortKey < rhs.sortKey
    }

    // Explicit Codable so the JSON backup always uses the compact raw string
    // ("fwd", "rev", "c3") instead of a synthesized keyed container.
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let template = CardTemplate(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown card template '\(raw)'"
            )
        }
        self = template
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

// MARK: - Rating

/// The four spaced-repetition answers. Int raw values (1–4) match the
/// convention used by Anki and most SM-2 literature, which keeps exported
/// JSON familiar and makes "rating >= .good" comparisons trivial.
enum Rating: Int, CaseIterable, Codable, Sendable, Comparable, Identifiable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .again: "Again"
        case .hard: "Hard"
        case .good: "Good"
        case .easy: "Easy"
        }
    }

    /// Anything except *Again* counts as a successful recall for retention stats.
    var isSuccessfulRecall: Bool { self != .again }

    static func < (lhs: Rating, rhs: Rating) -> Bool { lhs.rawValue < rhs.rawValue }
}

// MARK: - SchedulePhase

/// Where a template sits in the SM-2 lifecycle.
enum SchedulePhase: String, CaseIterable, Codable, Sendable {
    /// Never studied; gated by the daily new-card limit.
    case new
    /// Walking through the short learning steps (minutes).
    case learning
    /// Graduated; interval measured in days.
    case review
    /// Lapsed from review; walking relearning steps before returning.
    case relearning
}

// MARK: - StudyMode

/// Interaction styles. Every mode writes a `ReviewLog` and feeds the same
/// scheduler, so switching modes never forks a card's history.
enum StudyMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case flip
    case swipe
    case quiz
    case multipleChoice
    case matching

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .flip: "Classic Flip"
        case .swipe: "Swipe"
        case .quiz: "Quiz"
        case .multipleChoice: "Multiple Choice"
        case .matching: "Matching"
        }
    }
}

// MARK: - AppearanceMode

/// User-selectable appearance. `.dark` is the first-launch default.
/// The SwiftUI `ColorScheme` mapping lives in the Views layer so this file
/// stays free of UI frameworks.
enum AppearanceMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case dark
    case light
    case system

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dark: "Dark"
        case .light: "Light"
        case .system: "System"
        }
    }
}

// MARK: - CardOrder

/// How a session orders due cards.
enum CardOrder: String, CaseIterable, Codable, Sendable, Identifiable {
    /// Most overdue first, then new cards in creation order.
    case dueDate
    /// Due cards shuffled.
    case random
    /// Oldest cards first.
    case created

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dueDate: "Most Overdue First"
        case .random: "Shuffled"
        case .created: "Oldest First"
        }
    }
}

// MARK: - SwipeDirection

/// Physical swipe directions. The mapping to `Rating` is user-configurable
/// and stored in `UserPreferences`.
enum SwipeDirection: String, CaseIterable, Codable, Sendable, Identifiable {
    case left
    case down
    case right
    case up

    var id: String { rawValue }

    /// Default Anki-style mapping: Left = Again, Down = Hard,
    /// Right = Good, Up = Easy.
    var defaultRating: Rating {
        switch self {
        case .left: .again
        case .down: .hard
        case .right: .good
        case .up: .easy
        }
    }
}
