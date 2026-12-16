//
//  AppearanceMode+SwiftUI.swift
//  Rasti
//
//  UI-framework mapping kept out of the Models layer.
//

import SwiftUI

extension AppearanceMode {
    /// `nil` tells SwiftUI to follow the system setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}
