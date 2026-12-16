//
//  SchedulingSnapshot.swift
//  Rasti
//
//  A value copy of the schedule fields of one `CardScheduleState`.
//
//  Why a struct instead of passing the @Model object to the engine?
//  * `CardScheduleState` is a reference type bound to one ModelContext. The
//    engine must be a pure function: same input, same output, no hidden
//    writes. A value type makes that true by construction, because the engine
//    can only return a new snapshot and cannot mutate the store.
//  * It is Sendable, so scheduling can run off the main actor later.
//  * Tests build snapshots directly, without a database.
//

import Foundation

struct SchedulingSnapshot: Hashable, Sendable {
    var phase: SchedulePhase
    /// SM-2 ease factor (2.5 = 250 %).
    var easeFactor: Double
    /// Current review interval in whole days (0 while new or learning).
    var intervalDays: Double
    /// Index into the learning or relearning step list.
    var learningStepIndex: Int
    /// Consecutive successful answers since the last lapse.
    var repetitions: Int
    /// Times this template has lapsed from review.
    var lapses: Int
    /// When the template is next due.
    var dueDate: Date

    init(
        phase: SchedulePhase = .new,
        easeFactor: Double = SchedulerSettings.default.startingEase,
        intervalDays: Double = 0,
        learningStepIndex: Int = 0,
        repetitions: Int = 0,
        lapses: Int = 0,
        dueDate: Date = .now
    ) {
        self.phase = phase
        self.easeFactor = easeFactor
        self.intervalDays = intervalDays
        self.learningStepIndex = learningStepIndex
        self.repetitions = repetitions
        self.lapses = lapses
        self.dueDate = dueDate
    }
}
