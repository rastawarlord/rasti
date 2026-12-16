//
//  DeckAndPreferencesTests.swift
//  RastiTests
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Deck and preferences")
@MainActor
struct DeckAndPreferencesTests {
    let store = TestStore()

    @Test("Deck theme round-trips through its flat columns")
    func deckTheme() throws {
        let deck = Deck(name: "Bio", theme: DeckTheme.presets[2])
        store.context.insert(deck)
        try store.context.save()
        #expect(deck.theme == DeckTheme.presets[2])

        deck.theme = DeckTheme(accentHex: "#abc", badgeHex: "#000000", surfaceStyle: .filled)
        #expect(deck.themeAccentHex == "#AABBCC")
        #expect(deck.themeSurfaceStyleRaw == "filled")

        deck.themeSurfaceStyleRaw = "from-a-future-version"
        #expect(deck.theme.surfaceStyle == .standard)
    }

    @Test("First-launch preferences: dark mode, finite limits, Anki-style swipes")
    func preferenceDefaults() throws {
        let prefs = try UserPreferences.fetchOrCreate(in: store.context)
        #expect(prefs.appearance == .dark)
        #expect(prefs.dailyLimits == .default)
        #expect(prefs.schedulerSettings == .default)
        #expect(prefs.defaultStudyMode == .flip)
        #expect(prefs.cardOrder == .dueDate)
        #expect(prefs.showsIntervalPreviews)
        for direction in SwipeDirection.allCases {
            #expect(prefs.rating(for: direction) == direction.defaultRating)
        }
    }

    @Test("fetchOrCreate is idempotent")
    func fetchOrCreateIdempotent() throws {
        let first = try UserPreferences.fetchOrCreate(in: store.context)
        let second = try UserPreferences.fetchOrCreate(in: store.context)
        #expect(first.id == second.id)
        #expect(try store.count(UserPreferences.self) == 1)
    }

    @Test("Duplicates from sync collapse to the oldest record")
    func duplicatePreferences() throws {
        let older = UserPreferences(now: TestClock.reference)
        older.appearance = .light
        let newer = UserPreferences(now: TestClock.reference.addingTimeInterval(60))
        store.context.insert(newer)
        store.context.insert(older)
        try store.context.save()

        let keeper = try UserPreferences.fetchOrCreate(in: store.context)
        #expect(keeper.id == older.id)
        #expect(keeper.appearance == .light)
        #expect(try store.count(UserPreferences.self) == 1)
    }

    @Test("Unlimited limits keep the last finite value for when they are turned off")
    func unlimitedLimits() {
        let prefs = UserPreferences()
        prefs.dailyLimits = DailyLimits(newCardsPerDay: 35, reviewsPerDay: 500)
        prefs.dailyLimits = .unlimited
        #expect(prefs.dailyLimits == .unlimited)
        #expect(prefs.newCardsPerDay == 35)

        prefs.newCardsUnlimited = false
        #expect(prefs.dailyLimits.newCardsPerDay == 35)
        #expect(prefs.dailyLimits.reviewsPerDay == nil)
    }

    @Test("Scheduler settings written through preferences are validated")
    func schedulerThroughPreferences() {
        let prefs = UserPreferences()
        var settings = prefs.schedulerSettings
        settings.startingEase = 3.1
        settings.relearningStepsMinutes = [-1, 5]
        prefs.schedulerSettings = settings
        #expect(prefs.startingEase == 3.1)
        #expect(prefs.relearningStepsMinutes == [5])

        prefs.minimumEase = .nan   // e.g. corrupted import
        #expect(prefs.schedulerSettings.minimumEase == SchedulerSettings.default.minimumEase)
    }

    @Test("Swipe mapping is configurable")
    func swipeMapping() {
        let prefs = UserPreferences()
        prefs.setRating(.easy, for: .right)
        #expect(prefs.rating(for: .right) == .easy)
        prefs.swipeUpRatingRaw = 99
        #expect(prefs.rating(for: .up) == .easy) // invalid raw falls back to default
    }
}
