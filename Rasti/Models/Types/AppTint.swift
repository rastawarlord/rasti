//
//  AppTint.swift
//  Rasti
//
//  App-wide accent colour for buttons, switches and highlights. The choice is
//  stored in UserDefaults (not SwiftData), so it needs no database migration.
//

import SwiftUI

enum AppTint: String, CaseIterable, Identifiable {
    case standard
    case lavender
    case lightGreen
    case lightOrange

    static let storageKey = "appTint"

    /// The look the app opens in every time: light lavender (lavender colour in Light Mode).
    /// Settings can still change it for the session; the next launch goes back to this.
    static let launchTint: AppTint = .lavender
    static let launchAppearance: AppearanceMode = .light

    /// Called at launch. Sets the colour in UserDefaults and Light Mode in the preferences.
    static func applyLaunchLook(defaults: UserDefaults = .standard, preferences: UserPreferences?) {
        defaults.set(launchTint.rawValue, forKey: storageKey)
        preferences?.appearance = launchAppearance
    }

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: "Default"
        case .lavender: "Light lavender purple"
        case .lightGreen: "Light spring green"
        case .lightOrange: "Light orange"
        }
    }

    /// Accent colour. "Default" returns nil, so the system blue is used.
    var color: Color? {
        switch self {
        case .standard: nil
        case .lavender: Color(hex: "#C3A6FF")
        case .lightGreen: Color(hex: "#8FE3CF")
        case .lightOrange: Color(hex: "#FFD2B3")
        }
    }

    /// Accent for buttons, icons and the tab bar. Light mode uses a deeper
    /// shade of the same hue so controls stay readable on the pastel page
    /// (about 6 to 7 to 1 contrast). Dark mode keeps the pastel accent.
    func accent(for scheme: ColorScheme) -> Color? {
        if scheme == .dark { return color }
        switch self {
        case .standard: return nil
        case .lavender: return Color(hex: "#5B2FB8")
        case .lightGreen: return Color(hex: "#136B45")
        case .lightOrange: return Color(hex: "#8A4B12")
        }
    }

    /// Page background for the whole app. Light mode gets the pastel,
    /// dark mode a deep shade of the same hue. "Default" returns nil.
    func background(for scheme: ColorScheme) -> Color? {
        let light: String, dark: String
        switch self {
        case .standard: return nil
        case .lavender: light = "#E6DDF7"; dark = "#1F1830"
        case .lightGreen: light = "#D8F0E6"; dark = "#14261F"
        case .lightOrange: light = "#F7E3D3"; dark = "#2A1E16"
        }
        return Color(hex: scheme == .dark ? dark : light)
    }
}

/// Paints the app colour behind a tab's list or form. Used on each tab so the
/// background shows through the system's own list background.
struct AppPageBackground: ViewModifier {
    @AppStorage(AppTint.storageKey) private var appTintRaw = AppTint.launchTint.rawValue
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let tint = AppTint(rawValue: appTintRaw) ?? .standard
        if let background = tint.background(for: colorScheme) {
            content
                .scrollContentBackground(.hidden)
                .background(background.ignoresSafeArea())
        } else {
            content
        }
    }
}

extension View {
    func appPageBackground() -> some View {
        modifier(AppPageBackground())
    }
}
