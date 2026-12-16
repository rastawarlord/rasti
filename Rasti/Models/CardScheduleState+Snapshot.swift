//
//  CardScheduleState+Snapshot.swift
//  Rasti
//
//  Bridge between the persisted model and the pure engine. The engine never
//  sees the @Model object; the caller reads `snapshot`, runs the engine, then
//  assigns the result back. Keeping the bridge here (in Models) means the
//  Engines layer stays free of SwiftData.
//

import Foundation

extension CardScheduleState {
    var snapshot: SchedulingSnapshot {
        get {
            SchedulingSnapshot(
                phase: phase,
                easeFactor: easeFactor,
                intervalDays: intervalDays,
                learningStepIndex: learningStepIndex,
                repetitions: repetitions,
                lapses: lapses,
                dueDate: dueDate
            )
        }
        set {
            phase = newValue.phase
            easeFactor = newValue.easeFactor
            intervalDays = newValue.intervalDays
            learningStepIndex = newValue.learningStepIndex
            repetitions = newValue.repetitions
            lapses = newValue.lapses
            dueDate = newValue.dueDate
        }
    }
}
