//
//  SM2SchedulerTests.swift
//  RastiTests
//
//  Deterministic, database-free checks of every rating path: new, learning,
//  review, lapse, relearning, and the user-configurable parameters.
//  Expected values are worked out by hand from the default settings:
//  steps 1m/10m, relearn 10m, graduate 1d, easy 4d, ease 2.5,
//  Hard x1.2, Easy x1.3, lapse penalty 0.2.
//

import Foundation
import Testing
@testable import Rasti

@Suite("SM-2 scheduler")
struct SM2SchedulerTests {
    private let now = TestClock.reference
    private let day = SM2Scheduler.secondsPerDay
    private let minute = SM2Scheduler.secondsPerMinute

    private func review(
        ease: Double = 2.5,
        interval: Double = 4,
        reps: Int = 3,
        lapses: Int = 0
    ) -> SchedulingSnapshot {
        SchedulingSnapshot(phase: .review, easeFactor: ease, intervalDays: interval,
                           repetitions: reps, lapses: lapses, dueDate: now)
    }

    private func learning(index: Int) -> SchedulingSnapshot {
        SchedulingSnapshot(phase: .learning, easeFactor: 2.5, learningStepIndex: index, dueDate: now)
    }

    private func relearning(ease: Double = 2.3, interval: Double = 1, lapses: Int = 1) -> SchedulingSnapshot {
        SchedulingSnapshot(phase: .relearning, easeFactor: ease, intervalDays: interval,
                           lapses: lapses, dueDate: now)
    }

    private func scheduler(_ change: (inout SchedulerSettings) -> Void = { _ in }) -> SM2Scheduler {
        var settings = SchedulerSettings.default
        change(&settings)
        return SM2Scheduler(settings: settings)
    }

    private func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    // MARK: - New cards

    @Test("New card: Again and Hard repeat the first learning step")
    func newAgainHard() {
        let s = SM2Scheduler()
        for rating in [Rating.again, .hard] {
            let outcome = s.answer(SchedulingSnapshot(dueDate: now), rating: rating, now: now)
            #expect(outcome.snapshot.phase == .learning)
            #expect(outcome.snapshot.learningStepIndex == 0)
            #expect(outcome.waitSeconds == 1 * minute)
            #expect(!outcome.didGraduate)
        }
    }

    @Test("New card: Good moves to the second step, then graduates")
    func newGoodGraduates() {
        let s = SM2Scheduler()
        let first = s.answer(SchedulingSnapshot(dueDate: now), rating: .good, now: now)
        #expect(first.snapshot.phase == .learning)
        #expect(first.snapshot.learningStepIndex == 1)
        #expect(first.waitSeconds == 10 * minute)

        let second = s.answer(first.snapshot, rating: .good, now: now)
        #expect(second.didGraduate)
        #expect(second.snapshot.phase == .review)
        #expect(second.snapshot.intervalDays == 1)
        #expect(second.snapshot.repetitions == 1)
        #expect(second.waitSeconds == day)
    }

    @Test("New card: Easy graduates immediately to the easy interval")
    func newEasy() {
        let outcome = SM2Scheduler().answer(SchedulingSnapshot(dueDate: now), rating: .easy, now: now)
        #expect(outcome.didGraduate)
        #expect(outcome.snapshot.phase == .review)
        #expect(outcome.snapshot.intervalDays == 4)
        #expect(outcome.waitSeconds == 4 * day)
    }

    @Test("Due date is now plus the wait")
    func dueDateMatchesWait() {
        let outcome = SM2Scheduler().answer(SchedulingSnapshot(dueDate: now), rating: .good, now: now)
        #expect(outcome.snapshot.dueDate == now.addingTimeInterval(10 * minute))
    }

    // MARK: - Review cards

    @Test("Review Good: interval x ease, ease unchanged, repetitions up")
    func reviewGood() {
        let outcome = SM2Scheduler().answer(review(), rating: .good, now: now)
        #expect(outcome.snapshot.phase == .review)
        #expect(outcome.snapshot.intervalDays == 10)
        #expect(close(outcome.snapshot.easeFactor, 2.5))
        #expect(outcome.snapshot.repetitions == 4)
        #expect(outcome.waitSeconds == 10 * day)
        #expect(!outcome.didLapse)
    }

    @Test("Review Hard: interval x 1.2 rounded to whole days, ease down 0.15")
    func reviewHard() {
        let outcome = SM2Scheduler().answer(review(), rating: .hard, now: now)
        #expect(outcome.snapshot.intervalDays == 5)   // 4 x 1.2 = 4.8 -> 5
        #expect(close(outcome.snapshot.easeFactor, 2.35))
        #expect(outcome.snapshot.repetitions == 4)
    }

    @Test("Review Easy: interval x ease x 1.3, ease up 0.15")
    func reviewEasy() {
        let outcome = SM2Scheduler().answer(review(), rating: .easy, now: now)
        #expect(outcome.snapshot.intervalDays == 13)  // 4 x 2.5 x 1.3
        #expect(close(outcome.snapshot.easeFactor, 2.65))
    }

    @Test("Review Again: lapse, ease penalty, and entry into relearning")
    func reviewAgainLapses() {
        let outcome = SM2Scheduler().answer(review(), rating: .again, now: now)
        #expect(outcome.didLapse)
        #expect(outcome.snapshot.phase == .relearning)
        #expect(outcome.snapshot.lapses == 1)
        #expect(outcome.snapshot.repetitions == 0)
        #expect(close(outcome.snapshot.easeFactor, 2.3))
        #expect(outcome.snapshot.intervalDays == 1)   // default lapse multiplier 0 restarts at graduating interval
        #expect(outcome.waitSeconds == 10 * minute)
    }

    @Test("Ease never drops below the minimum on Again or Hard")
    func easeFloor() {
        let s = SM2Scheduler()
        let again = s.answer(review(ease: 1.3), rating: .again, now: now)
        let hard = s.answer(review(ease: 1.3), rating: .hard, now: now)
        #expect(close(again.snapshot.easeFactor, 1.3))
        #expect(close(hard.snapshot.easeFactor, 1.3))
    }

    @Test("Lapses accumulate across repeated Again answers")
    func repeatedLapses() {
        let s = SM2Scheduler()
        let first = s.answer(review(), rating: .again, now: now)
        // Relearn to review, then lapse again.
        let graduated = s.answer(first.snapshot, rating: .good, now: now)
        #expect(graduated.snapshot.phase == .review)
        let second = s.answer(graduated.snapshot, rating: .again, now: now)
        #expect(second.snapshot.lapses == 2)
    }

    // MARK: - Relearning

    @Test("Relearning Good on the last step returns to review with the post-lapse interval")
    func relearningGraduates() {
        let outcome = SM2Scheduler().answer(relearning(), rating: .good, now: now)
        #expect(outcome.didGraduate)
        #expect(outcome.snapshot.phase == .review)
        #expect(outcome.snapshot.intervalDays == 1)
        #expect(outcome.snapshot.lapses == 1)          // lapse count survives relearning
        #expect(outcome.waitSeconds == day)
    }

    @Test("Relearning Again stays in relearning without counting a second lapse")
    func relearningAgain() {
        let outcome = SM2Scheduler().answer(relearning(), rating: .again, now: now)
        #expect(outcome.snapshot.phase == .relearning)
        #expect(outcome.snapshot.lapses == 1)
        #expect(!outcome.didLapse)
        #expect(outcome.waitSeconds == 10 * minute)
    }

    @Test("Relearning Easy returns to review using review maths")
    func relearningEasy() {
        let outcome = SM2Scheduler().answer(relearning(ease: 2.3, interval: 1), rating: .easy, now: now)
        #expect(outcome.snapshot.phase == .review)
        #expect(outcome.snapshot.intervalDays == 3)    // 1 x 2.45 x 1.3 = 3.185 -> 3
        #expect(outcome.didGraduate == false)          // review path reports no graduation
    }

    // MARK: - Learning steps

    @Test("Learning Hard repeats the current step without advancing")
    func learningHard() {
        let outcome = SM2Scheduler().answer(learning(index: 1), rating: .hard, now: now)
        #expect(outcome.snapshot.learningStepIndex == 1)
        #expect(outcome.waitSeconds == 10 * minute)
    }

    @Test("Learning Again resets to the first step")
    func learningAgain() {
        let outcome = SM2Scheduler().answer(learning(index: 1), rating: .again, now: now)
        #expect(outcome.snapshot.learningStepIndex == 0)
        #expect(outcome.waitSeconds == 1 * minute)
    }

    @Test("Stale step index is clamped rather than crashing")
    func staleStepIndex() {
        let outcome = SM2Scheduler().answer(learning(index: 99), rating: .hard, now: now)
        #expect(outcome.snapshot.learningStepIndex == 1)
        #expect(outcome.waitSeconds == 10 * minute)
    }

    // MARK: - Configurable parameters

    @Test("Empty learning steps send a new card straight to review")
    func emptySteps() {
        let s = scheduler { $0.learningStepsMinutes = [] }
        let outcome = s.answer(SchedulingSnapshot(dueDate: now), rating: .good, now: now)
        #expect(outcome.didGraduate)
        #expect(outcome.snapshot.intervalDays == 1)
    }

    @Test("Interval modifier scales every review interval")
    func intervalModifier() {
        let outcome = scheduler { $0.intervalModifier = 1.5 }.answer(review(), rating: .good, now: now)
        #expect(outcome.snapshot.intervalDays == 15)  // 4 x 2.5 x 1.5
    }

    @Test("Lapse multiplier keeps part of the interval after a lapse")
    func lapseMultiplier() {
        let s = scheduler { $0.lapseIntervalMultiplier = 0.5 }
        let outcome = s.answer(review(interval: 20), rating: .again, now: now)
        #expect(outcome.snapshot.intervalDays == 10)
    }

    @Test("Maximum interval is a hard ceiling")
    func maximumInterval() {
        let s = scheduler { $0.maximumIntervalDays = 30 }
        let outcome = s.answer(review(interval: 25), rating: .good, now: now)
        #expect(outcome.snapshot.intervalDays == 30)  // 25 x 2.5 = 62.5, capped
    }

    @Test("Larger user values are kept, not capped to a default")
    func noArtificialCap() {
        let s = scheduler { $0.easyBonus = 3.0 }
        let outcome = s.answer(review(interval: 100), rating: .easy, now: now)
        #expect(outcome.snapshot.intervalDays == 750)  // 100 x 2.5 x 3.0 (ease bonus applies after)
    }

    @Test("Invalid settings are repaired before they reach the engine")
    func invalidSettingsRepaired() {
        let s = scheduler { $0.minimumEase = .nan; $0.learningStepsMinutes = [-5, 0] }
        #expect(s.settings.minimumEase == SchedulerSettings.default.minimumEase)
        #expect(s.settings.learningStepsMinutes.isEmpty)
    }

    // MARK: - Previews

    @Test("Preview labels for a new card")
    func previewsNew() {
        let labels = SM2Scheduler().previewLabels(for: SchedulingSnapshot(dueDate: now))
        #expect(labels[.again] == "1m")
        #expect(labels[.hard] == "1m")
        #expect(labels[.good] == "10m")
        #expect(labels[.easy] == "4d")
    }

    @Test("Preview labels for a review card")
    func previewsReview() {
        let labels = SM2Scheduler().previewLabels(for: review())
        #expect(labels[.again] == "10m")
        #expect(labels[.hard] == "5d")
        #expect(labels[.good] == "10d")
        #expect(labels[.easy] == "13d")
    }

    @Test("Preview labels cover every rating")
    func previewsComplete() {
        let labels = SM2Scheduler().previewLabels(for: review())
        #expect(Set(labels.keys) == Set(Rating.allCases))
    }

    @Test("For a review card, waits never decrease from Again to Easy")
    func monotonicWaits() {
        let s = SM2Scheduler()
        let waits = Rating.allCases.map { s.answer(review(), rating: $0, now: now).waitSeconds }
        #expect(waits == waits.sorted())
    }

    @Test("Same input always gives the same output")
    func deterministic() {
        let s = SM2Scheduler()
        let a = s.answer(review(), rating: .hard, now: now)
        let b = s.answer(review(), rating: .hard, now: now)
        #expect(a == b)
    }

    @Test("Answering never mutates the input snapshot")
    func valueSemantics() {
        let input = review()
        _ = SM2Scheduler().answer(input, rating: .again, now: now)
        #expect(input == review())
    }
}
