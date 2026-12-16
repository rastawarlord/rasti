//
//  SchedulerSettings.swift
//  Rasti
//
//  An immutable, Sendable snapshot of the SM-2 tuning values.
//
//  Why a separate struct instead of letting the scheduler read
//  `UserPreferences` directly?
//  * `UserPreferences` is a SwiftData `@Model` (a non-Sendable reference type
//    bound to one ModelContext). The SM-2 engine should be a pure function
//    that can run anywhere, be unit-tested without a database, and be reused
//    on macOS. Passing a value snapshot gives it all three properties.
//  * Validation lives here, once. Whatever a synced record contains (an older
//    app version, a hand-edited JSON import), the engine only ever sees values
//    that produce a mathematically valid schedule.
//
//  Validation philosophy: Rasti does not cap user preferences. We only repair
//  values that would break the maths (NaN, negatives, zero multipliers, an
//  ease below 1.0 that would shrink intervals on "Good", or intervals so large
//  they overflow `Date`).
//

import Foundation

struct SchedulerSettings: Hashable, Codable, Sendable {
    /// Ease a brand-new template starts with (Anki default 2.5 = 250 %).
    var startingEase: Double
    /// Floor the ease can never drop below after lapses.
    var minimumEase: Double
    /// First review interval after leaving learning with *Good*, in days.
    var graduatingIntervalDays: Double
    /// Interval when a new/learning card is answered *Easy*, in days.
    var easyIntervalDays: Double
    /// Extra multiplier applied to *Easy* answers in review.
    var easyBonus: Double
    /// Multiplier for *Hard* answers in review.
    var hardIntervalMultiplier: Double
    /// Ease subtracted on a lapse (*Again* in review), e.g. 0.20.
    var lapseEasePenalty: Double
    /// Fraction of the old interval kept after a lapse (0 = start over).
    var lapseIntervalMultiplier: Double
    /// Global multiplier on every review interval (retention dial).
    var intervalModifier: Double
    /// Hard ceiling on any interval, in days.
    var maximumIntervalDays: Double
    /// Learning steps for new cards, in minutes.
    var learningStepsMinutes: [Double]
    /// Relearning steps after a lapse, in minutes.
    var relearningStepsMinutes: [Double]

    static let `default` = SchedulerSettings(
        startingEase: 2.5,
        minimumEase: 1.3,
        graduatingIntervalDays: 1,
        easyIntervalDays: 4,
        easyBonus: 1.3,
        hardIntervalMultiplier: 1.2,
        lapseEasePenalty: 0.2,
        lapseIntervalMultiplier: 0,
        intervalModifier: 1,
        maximumIntervalDays: 36_500,
        learningStepsMinutes: [1, 10],
        relearningStepsMinutes: [10]
    )

    /// 100 years. Large enough to be "unlimited" in practice, small enough
    /// that `Date.addingTimeInterval` can never overflow.
    static let absoluteMaximumIntervalDays: Double = 36_500

    /// Returns a copy with every value repaired into a valid range.
    func validated() -> SchedulerSettings {
        let d = SchedulerSettings.default
        func finite(_ value: Double, _ fallback: Double) -> Double {
            value.isFinite ? value : fallback
        }
        func steps(_ values: [Double]) -> [Double] {
            values.filter { $0.isFinite && $0 > 0 }
        }

        var s = self
        s.minimumEase = max(1.0, finite(minimumEase, d.minimumEase))
        s.startingEase = max(s.minimumEase, finite(startingEase, d.startingEase))
        s.maximumIntervalDays = min(
            SchedulerSettings.absoluteMaximumIntervalDays,
            max(1, finite(maximumIntervalDays, d.maximumIntervalDays))
        )
        s.graduatingIntervalDays = min(
            s.maximumIntervalDays,
            max(1, finite(graduatingIntervalDays, d.graduatingIntervalDays))
        )
        s.easyIntervalDays = min(
            s.maximumIntervalDays,
            max(s.graduatingIntervalDays, finite(easyIntervalDays, d.easyIntervalDays))
        )
        s.easyBonus = max(1.0, finite(easyBonus, d.easyBonus))
        s.hardIntervalMultiplier = max(0.1, finite(hardIntervalMultiplier, d.hardIntervalMultiplier))
        s.lapseEasePenalty = max(0, finite(lapseEasePenalty, d.lapseEasePenalty))
        s.lapseIntervalMultiplier = min(1, max(0, finite(lapseIntervalMultiplier, d.lapseIntervalMultiplier)))
        s.intervalModifier = max(0.1, finite(intervalModifier, d.intervalModifier))
        s.learningStepsMinutes = steps(learningStepsMinutes)
        s.relearningStepsMinutes = steps(relearningStepsMinutes)
        return s
    }
}

/// Daily study limits. `nil` means unlimited, which is a first-class choice
/// rather than "a very large number".
struct DailyLimits: Hashable, Codable, Sendable {
    var newCardsPerDay: Int?
    var reviewsPerDay: Int?

    static let `default` = DailyLimits(newCardsPerDay: 20, reviewsPerDay: 200)
    static let unlimited = DailyLimits(newCardsPerDay: nil, reviewsPerDay: nil)
}
