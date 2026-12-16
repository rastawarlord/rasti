//
//  UserPreferences.swift
//  Rasti
//
//  Every user setting, as ONE synced record, so a change on the iPad
//  appears on the iPhone. Stored in SwiftData (not UserDefaults/@AppStorage)
//  because UserDefaults does not sync through CloudKit and
//  NSUbiquitousKeyValueStore has a 1 MB / 1024-key cap and no relationship
//  to the rest of the data, which complicates JSON backup.
//
//  "Singleton" under CloudKit: CloudKit cannot enforce "exactly one row".
//  Two devices launched for the first time while offline will each create a
//  record, and both arrive after sync. `fetchOrCreate(in:)` resolves this the
//  same way on every device: keep the OLDEST record (the user's original
//  settings), delete the rest. Because the choice is deterministic, devices
//  never delete each other's keeper.
//
//  Enum-valued settings are stored as raw primitives (see StudyTypes.swift).
//  Limits use an explicit `…Unlimited` Bool instead of an optional Int,
//  because "nil" in a synced record is ambiguous ("unlimited" or "not yet
//  synced/old version?"), and a Bool keeps the user's last finite number for
//  when they turn unlimited off again.
//

import Foundation
import SwiftData

@Model
final class UserPreferences {
    var id: UUID = UUID()
    var createdAt: Date = Date.now
    var modifiedAt: Date = Date.now
    /// Lets future versions migrate settings semantics in code without a
    /// SwiftData schema migration.
    var settingsVersion: Int = 1

    // MARK: Appearance

    /// Dark by default on first launch.
    var appearanceRaw: String = "dark"

    // MARK: Daily limits (never artificially capped)

    var newCardsPerDay: Int = 20
    var newCardsUnlimited: Bool = false
    var reviewsPerDay: Int = 200
    var reviewsUnlimited: Bool = false
    /// Hour (0–23, local time) at which a new study day starts. 4 AM matches
    /// Anki and keeps late-night sessions in "today" for streaks and limits.
    var dayStartHour: Int = 4

    // MARK: SM-2 tuning (see SchedulerSettings for meaning and validation)

    var startingEase: Double = 2.5
    var minimumEase: Double = 1.3
    var graduatingIntervalDays: Double = 1
    var easyIntervalDays: Double = 4
    var easyBonus: Double = 1.3
    var hardIntervalMultiplier: Double = 1.2
    var lapseEasePenalty: Double = 0.2
    var lapseIntervalMultiplier: Double = 0
    var intervalModifier: Double = 1
    var maximumIntervalDays: Double = 36_500
    var learningStepsMinutes: [Double] = [1, 10]
    var relearningStepsMinutes: [Double] = [10]
    var showsIntervalPreviews: Bool = true

    // MARK: Session behaviour

    var defaultStudyModeRaw: String = "flip"
    var cardOrderRaw: String = "dueDate"
    var autoShowsHints: Bool = false
    var swipeGesturesEnabled: Bool = true
    /// 0 = needs a long drag, 1 = hair trigger. Mapped to points in the
    /// Views layer, so it adapts to iPhone and iPad screen sizes.
    var swipeSensitivity: Double = 0.5
    /// Rating raw value (1–4) for each swipe direction.
    var swipeLeftRatingRaw: Int = 1
    var swipeDownRatingRaw: Int = 2
    var swipeRightRatingRaw: Int = 3
    var swipeUpRatingRaw: Int = 4
    var hapticsEnabled: Bool = true

    init(now: Date = .now) {
        self.id = UUID()
        self.createdAt = now
        self.modifiedAt = now
    }
}

// MARK: - Typed accessors

extension UserPreferences {
    var appearance: AppearanceMode {
        get { AppearanceMode(rawValue: appearanceRaw) ?? .dark }
        set { appearanceRaw = newValue.rawValue }
    }

    var defaultStudyMode: StudyMode {
        get { StudyMode(rawValue: defaultStudyModeRaw) ?? .flip }
        set { defaultStudyModeRaw = newValue.rawValue }
    }

    var cardOrder: CardOrder {
        get { CardOrder(rawValue: cardOrderRaw) ?? .dueDate }
        set { cardOrderRaw = newValue.rawValue }
    }

    var dailyLimits: DailyLimits {
        get {
            DailyLimits(
                newCardsPerDay: newCardsUnlimited ? nil : max(0, newCardsPerDay),
                reviewsPerDay: reviewsUnlimited ? nil : max(0, reviewsPerDay)
            )
        }
        set {
            newCardsUnlimited = newValue.newCardsPerDay == nil
            if let value = newValue.newCardsPerDay { newCardsPerDay = max(0, value) }
            reviewsUnlimited = newValue.reviewsPerDay == nil
            if let value = newValue.reviewsPerDay { reviewsPerDay = max(0, value) }
        }
    }

    /// Validated snapshot for the scheduler engine.
    var schedulerSettings: SchedulerSettings {
        get {
            SchedulerSettings(
                startingEase: startingEase,
                minimumEase: minimumEase,
                graduatingIntervalDays: graduatingIntervalDays,
                easyIntervalDays: easyIntervalDays,
                easyBonus: easyBonus,
                hardIntervalMultiplier: hardIntervalMultiplier,
                lapseEasePenalty: lapseEasePenalty,
                lapseIntervalMultiplier: lapseIntervalMultiplier,
                intervalModifier: intervalModifier,
                maximumIntervalDays: maximumIntervalDays,
                learningStepsMinutes: learningStepsMinutes,
                relearningStepsMinutes: relearningStepsMinutes
            ).validated()
        }
        set {
            let s = newValue.validated()
            startingEase = s.startingEase
            minimumEase = s.minimumEase
            graduatingIntervalDays = s.graduatingIntervalDays
            easyIntervalDays = s.easyIntervalDays
            easyBonus = s.easyBonus
            hardIntervalMultiplier = s.hardIntervalMultiplier
            lapseEasePenalty = s.lapseEasePenalty
            lapseIntervalMultiplier = s.lapseIntervalMultiplier
            intervalModifier = s.intervalModifier
            maximumIntervalDays = s.maximumIntervalDays
            learningStepsMinutes = s.learningStepsMinutes
            relearningStepsMinutes = s.relearningStepsMinutes
        }
    }

    func rating(for direction: SwipeDirection) -> Rating {
        let raw: Int
        switch direction {
        case .left: raw = swipeLeftRatingRaw
        case .down: raw = swipeDownRatingRaw
        case .right: raw = swipeRightRatingRaw
        case .up: raw = swipeUpRatingRaw
        }
        return Rating(rawValue: raw) ?? direction.defaultRating
    }

    func setRating(_ rating: Rating, for direction: SwipeDirection) {
        switch direction {
        case .left: swipeLeftRatingRaw = rating.rawValue
        case .down: swipeDownRatingRaw = rating.rawValue
        case .right: swipeRightRatingRaw = rating.rawValue
        case .up: swipeUpRatingRaw = rating.rawValue
        }
    }

    func touch(_ now: Date = .now) {
        modifiedAt = now
    }
}

// MARK: - Singleton resolution

extension UserPreferences {
    /// Deterministic winner among duplicates: oldest `createdAt`, then
    /// lowest UUID string. Returns `nil` for an empty array.
    static func canonical(among candidates: [UserPreferences]) -> UserPreferences? {
        candidates.min { lhs, rhs in
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    /// Returns the single preferences record, creating it on first launch
    /// and deleting duplicates that arrived through sync. Safe to call on
    /// every launch and after every remote CloudKit import.
    @discardableResult
    static func fetchOrCreate(in context: ModelContext, now: Date = .now) throws -> UserPreferences {
        let all = try context.fetch(FetchDescriptor<UserPreferences>())
        guard let keeper = canonical(among: all) else {
            let created = UserPreferences(now: now)
            context.insert(created)
            try context.save()
            return created
        }
        let duplicates = all.filter { $0.persistentModelID != keeper.persistentModelID }
        if !duplicates.isEmpty {
            for duplicate in duplicates { context.delete(duplicate) }
            try context.save()
        }
        return keeper
    }
}
