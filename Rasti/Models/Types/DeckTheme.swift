//
//  DeckTheme.swift
//  Rasti
//
//  A deck's colour theme as a plain value type. `Deck` persists its three
//  parts as flat primitive columns (two hex strings and one raw string) and
//  rebuilds this struct on read. Flat primitives were chosen over storing the
//  struct as a Codable composite attribute because they are the most
//  predictable shape for CloudKit mirroring on iOS 17.0 and they can be
//  extended with new optional/defaulted columns without a migration.
//
//  Colours are stored as "#RRGGBB" strings rather than SwiftUI `Color` or
//  `UIColor` so the Models layer stays UI-framework-free (portable to macOS)
//  and the JSON backup is human-readable. Conversion to `Color`, plus
//  contrast checks, happens in the Views layer.
//

import Foundation

/// How a deck's card faces are drawn.
enum DeckSurfaceStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    /// System grouped background with an accent-tinted border.
    case standard
    /// Soft wash of the accent colour behind the text.
    case tinted
    /// Solid accent fill with automatically chosen contrasting text.
    case filled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: "Standard"
        case .tinted: "Tinted"
        case .filled: "Filled"
        }
    }
}

struct DeckTheme: Hashable, Codable, Sendable {
    /// Accent tint for buttons, progress rings and borders ("#RRGGBB").
    var accentHex: String
    /// Badge colour for due/new counts ("#RRGGBB").
    var badgeHex: String
    var surfaceStyle: DeckSurfaceStyle

    init(accentHex: String, badgeHex: String, surfaceStyle: DeckSurfaceStyle) {
        self.accentHex = DeckTheme.normalizedHex(accentHex) ?? DeckTheme.default.accentHex
        self.badgeHex = DeckTheme.normalizedHex(badgeHex) ?? DeckTheme.default.badgeHex
        self.surfaceStyle = surfaceStyle
    }

    /// Private memberwise path used for constants so `default` cannot recurse.
    private init(validatedAccent: String, validatedBadge: String, surfaceStyle: DeckSurfaceStyle) {
        self.accentHex = validatedAccent
        self.badgeHex = validatedBadge
        self.surfaceStyle = surfaceStyle
    }

    /// iOS system blue accent, system orange badges.
    static let `default` = DeckTheme(validatedAccent: "#0A84FF", validatedBadge: "#FF9F0A", surfaceStyle: .standard)

    /// Starter palette offered in the deck editor. Values are the dark-mode
    /// variants of Apple's system colours, which keep strong contrast on the
    /// default dark background.
    static let presets: [DeckTheme] = [
        .default,
        DeckTheme(validatedAccent: "#30D158", validatedBadge: "#FFD60A", surfaceStyle: .standard), // green
        DeckTheme(validatedAccent: "#BF5AF2", validatedBadge: "#FF375F", surfaceStyle: .tinted),   // purple
        DeckTheme(validatedAccent: "#FF9F0A", validatedBadge: "#0A84FF", surfaceStyle: .tinted),   // orange
        DeckTheme(validatedAccent: "#FF375F", validatedBadge: "#64D2FF", surfaceStyle: .filled),   // pink
        DeckTheme(validatedAccent: "#64D2FF", validatedBadge: "#FF9F0A", surfaceStyle: .standard), // cyan
        DeckTheme(validatedAccent: "#C3A6FF", validatedBadge: "#E8DCFF", surfaceStyle: .tinted),   // pastel lavender purple
        DeckTheme(validatedAccent: "#A8E6C1", validatedBadge: "#D6C8FF", surfaceStyle: .standard), // pastel lavender green
        DeckTheme(validatedAccent: "#8FE3CF", validatedBadge: "#CFF5EA", surfaceStyle: .standard), // pastel seafoam green
        DeckTheme(validatedAccent: "#FFD2B3", validatedBadge: "#FFEBDD", surfaceStyle: .standard), // light orange popsicle (softer)
    ]

    /// Accepts "RGB", "#RGB", "RRGGBB" or "#RRGGBB" (any case, surrounding
    /// whitespace ignored) and returns canonical "#RRGGBB", or `nil` if invalid.
    static func normalizedHex(_ input: String) -> String? {
        var hex = input.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.allSatisfy({ $0.isHexDigit }) else { return nil }
        switch hex.count {
        case 3: hex = hex.map { "\($0)\($0)" }.joined()
        case 6: break
        default: return nil
        }
        return "#" + hex
    }
}
