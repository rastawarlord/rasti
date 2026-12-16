//
//  LaunchLookTests.swift
//  RastiTests
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@MainActor
struct LaunchLookTests {
    @Test("Launch look is lavender in Light Mode")
    func launchValues() {
        #expect(AppTint.launchTint == .lavender)
        #expect(AppTint.launchAppearance == .light)
    }

    @Test("Opening the app resets a changed colour and Dark Mode to light lavender")
    func applyResets() throws {
        let defaults = try #require(UserDefaults(suiteName: "LaunchLookTests"))
        defaults.removePersistentDomain(forName: "LaunchLookTests")
        defaults.set(AppTint.lightGreen.rawValue, forKey: AppTint.storageKey)
        let context = ModelContext(PersistenceController.makeInMemoryContainer())
        let prefs = try UserPreferences.fetchOrCreate(in: context)
        prefs.appearance = .dark

        AppTint.applyLaunchLook(defaults: defaults, preferences: prefs)

        #expect(defaults.string(forKey: AppTint.storageKey) == AppTint.lavender.rawValue)
        #expect(prefs.appearance == .light)
        #expect(AppTint.lavender.background(for: .light) != nil)
    }
}
