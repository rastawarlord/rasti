//
//  SM2Scheduler.swift
//  Rasti
//
//  Pure spaced-repetition engine. Given a template's current schedule, a
//  rating and "now", it returns the next schedule and how long until the card
//  is due again. It does no I/O, reads no clock (the caller passes `now`) and
//  imports only Foundation, so every path is testable and deterministic.
//
//  Architecture choices:
//  * A `struct` holding validated `SchedulerSettings`, not a class. There is
//    no mutable state between calls, so one instance can be shared freely.
//  * `answer` returns a new `SchedulingSnapshot` and never mutates its input.
//    Writing back to SwiftData is the caller's job (the ViewModel), so a bug
//    here cannot corrupt the store.
//  * Learning and review are separate code paths, because they use different
//    units (minutes in steps, days in intervals) and different rules.
//  * Previews reuse `answer` itself, so the label shown on a button is always
//    the interval that the rating would actually produce. The two cannot drift.
//
//  Fixed SM-2 deltas: Hard lowers ease by 0.15 and Easy raises it by 0.15,
//  the values Anki uses. They are not user settings because the roadmap's
//  tuning list does not include them.
//

import Foundation

/// Result of one answer.
struct ScheduleOutcome: Hashable, Sendable {
    /// The schedule to store.
    var snapshot: SchedulingSnapshot
    /// Seconds from now until the template is due again.
    var waitSeconds: Double
    /// True when a review card was answered *Again* and entered relearning.
    var didLapse: Bool
    /// True when the card left learning or relearning for review.
    var didGraduate: Bool
}

struct SM2Scheduler: Sendable {
    static let secondsPerMinute: Double = 60
    static let secondsPerDay: Double = 86_400
    static let hardEasePenalty: Double = 0.15
    static let easyEaseBonus: Double = 0.15
    /// Review intervals never drop below one day.
    static let minimumReviewIntervalDays: Double = 1

    /// Already validated, so no branch below has to guard against NaN, zero or negative settings.
    let settings: SchedulerSettings

    init(settings: SchedulerSettings = .default) {
        self.settings = settings.validated()
    }

    /// Internal result of one transition, before `dueDate` is set.
    private struct Step {
        var waitSeconds: Double
        var graduated: Bool = false
        var lapsed: Bool = false
    }

    // MARK: - Public API

    func answer(_ state: SchedulingSnapshot, rating: Rating, now: Date) -> ScheduleOutcome {
        var next = state
        let step: Step

        switch state.phase {
        case .new, .learning:
            step = answerLearning(&next, rating: rating, steps: settings.learningStepsMinutes, isRelearning: false)
        case .relearning:
            if rating == .easy {
                // Easy skips the remaining relearning steps and uses review maths.
                next.phase = .review
                step = answerReview(&next, rating: .easy)
            } else {
                step = answerLearning(&next, rating: rating, steps: settings.relearningStepsMinutes, isRelearning: true)
            }
        case .review:
            step = answerReview(&next, rating: rating)
        }

        next.dueDate = now.addingTimeInterval(step.waitSeconds)
        return ScheduleOutcome(
            snapshot: next,
            waitSeconds: step.waitSeconds,
            didLapse: step.lapsed,
            didGraduate: step.graduated
        )
    }

    /// Human-readable next-interval label for each of the four buttons.
    /// `now` is pinned to the state's own due date, so the labels are a pure
    /// function of the state. Only the durations are used.
    func previewLabels(for state: SchedulingSnapshot) -> [Rating: String] {
        var labels: [Rating: String] = [:]
        for rating in Rating.allCases {
            let outcome = answer(state, rating: rating, now: state.dueDate)
            labels[rating] = IntervalFormatter.label(seconds: outcome.waitSeconds)
        }
        return labels
    }

    // MARK: - Learning and relearning

    private func answerLearning(
        _ s: inout SchedulingSnapshot,
        rating: Rating,
        steps: [Double],
        isRelearning: Bool
    ) -> Step {
        // No steps configured: go straight to review.
        guard !steps.isEmpty else {
            return graduate(&s, rating: rating, isRelearning: isRelearning)
        }

        s.phase = isRelearning ? .relearning : .learning
        let lastIndex = steps.count - 1

        switch rating {
        case .again:
            s.learningStepIndex = 0
            return Step(waitSeconds: steps[0] * SM2Scheduler.secondsPerMinute)

        case .hard:
            // Repeat the current step rather than advancing or resetting.
            let index = min(max(s.learningStepIndex, 0), lastIndex)
            s.learningStepIndex = index
            return Step(waitSeconds: steps[index] * SM2Scheduler.secondsPerMinute)

        case .good:
            let nextIndex = min(max(s.learningStepIndex, 0), lastIndex) + 1
            if nextIndex <= lastIndex {
                s.learningStepIndex = nextIndex
                return Step(waitSeconds: steps[nextIndex] * SM2Scheduler.secondsPerMinute)
            }
            return graduate(&s, rating: .good, isRelearning: isRelearning)

        case .easy:
            return graduate(&s, rating: .easy, isRelearning: isRelearning)
        }
    }

    private func graduate(_ s: inout SchedulingSnapshot, rating: Rating, isRelearning: Bool) -> Step {
        s.phase = .review
        s.learningStepIndex = 0
        s.repetitions += 1

        if isRelearning {
            // The post-lapse interval was already set when the card lapsed.
            return Step(waitSeconds: s.intervalDays * SM2Scheduler.secondsPerDay, graduated: true)
        }

        let days = rating == .easy ? settings.easyIntervalDays : settings.graduatingIntervalDays
        s.intervalDays = clampedDays(days)
        return Step(waitSeconds: s.intervalDays * SM2Scheduler.secondsPerDay, graduated: true)
    }

    // MARK: - Review

    private func answerReview(_ s: inout SchedulingSnapshot, rating: Rating) -> Step {
        let newIntervalDays: Double

        switch rating {
        case .again:
            s.lapses += 1
            s.repetitions = 0
            s.easeFactor = max(settings.minimumEase, s.easeFactor - settings.lapseEasePenalty)
            // The surviving interval after a lapse. The default multiplier of 0
            // restarts from the graduating interval.
            let surviving = s.intervalDays * settings.lapseIntervalMultiplier
            s.intervalDays = clampedDays(max(settings.graduatingIntervalDays, surviving))

            guard !settings.relearningStepsMinutes.isEmpty else {
                s.phase = .review
                return Step(waitSeconds: s.intervalDays * SM2Scheduler.secondsPerDay, lapsed: true)
            }
            s.phase = .relearning
            s.learningStepIndex = 0
            return Step(
                waitSeconds: settings.relearningStepsMinutes[0] * SM2Scheduler.secondsPerMinute,
                lapsed: true
            )

        case .hard:
            s.easeFactor = max(settings.minimumEase, s.easeFactor - SM2Scheduler.hardEasePenalty)
            newIntervalDays = s.intervalDays * settings.hardIntervalMultiplier

        case .good:
            newIntervalDays = s.intervalDays * s.easeFactor

        case .easy:
            // The interval uses the ease the card had when answered; the bonus
            // only affects the next review.
            newIntervalDays = s.intervalDays * s.easeFactor * settings.easyBonus
            s.easeFactor += SM2Scheduler.easyEaseBonus
        }

        s.repetitions += 1
        s.intervalDays = reviewInterval(newIntervalDays)
        return Step(waitSeconds: s.intervalDays * SM2Scheduler.secondsPerDay)
    }

    // MARK: - Interval helpers

    /// Whole days within [1, maximum], after the user's global modifier.
    private func reviewInterval(_ raw: Double) -> Double {
        let scaled = (raw * settings.intervalModifier).rounded()
        return min(settings.maximumIntervalDays, max(SM2Scheduler.minimumReviewIntervalDays, scaled))
    }

    /// Whole days within [1, maximum], without the modifier. Used for
    /// graduating and post-lapse intervals, which the user sets directly.
    private func clampedDays(_ raw: Double) -> Double {
        min(settings.maximumIntervalDays, max(SM2Scheduler.minimumReviewIntervalDays, raw.rounded()))
    }
}
