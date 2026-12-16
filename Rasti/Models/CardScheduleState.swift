//
//  CardScheduleState.swift
//  Rasti
//
//  SM-2 progress for ONE template of ONE card: "Spanish→English",
//  "English→Spanish", "cloze group 2", etc.
//
//  Why a separate entity instead of scheduling columns on Flashcard?
//  * Independence: reviewing Front→Back must not inflate Back→Front. Separate
//    rows make that structural rather than a convention.
//  * Unbounded templates: a cloze note can have any number of groups. A fixed
//    set of columns can't model that; a to-many relationship can.
//  * Sync granularity: CloudKit resolves conflicts per record. Reviewing c1 on
//    the iPhone and c2 on the iPad touches two different records, so neither
//    review overwrites the other.
//  * Queries: "what is due now" is a fetch on this one entity's `dueDate`.
//

import Foundation
import SwiftData

@Model
final class CardScheduleState {
    var id: UUID = UUID()

    /// Persisted `CardTemplate.rawValue` ("fwd", "rev", "c1", …).
    var templateKey: String = "fwd"

    /// Persisted raw `SchedulePhase`.
    var phaseRaw: String = "new"

    /// SM-2 ease factor (2.5 = 250 %).
    var easeFactor: Double = 2.5
    /// Current review interval in days. Double so fractional modifiers and
    /// fuzz don't accumulate rounding error; 0 while new/learning.
    var intervalDays: Double = 0
    /// Next time this template should be shown. New templates are due
    /// immediately (still gated by the daily new-card limit).
    var dueDate: Date = Date.now
    /// Index into the learning or relearning steps while in those phases.
    var learningStepIndex: Int = 0

    /// Consecutive successful reviews since the last lapse (classic SM-2 "n").
    var repetitions: Int = 0
    /// Times this template fell from review back to relearning.
    var lapses: Int = 0
    /// Total answers ever recorded, all modes.
    var totalReviews: Int = 0
    var lastReviewedAt: Date?

    var createdAt: Date = Date.now

    // MARK: Relationships

    /// Inverse declared on `Flashcard.scheduleStates`.
    var card: Flashcard?

    /// Review history for this template. `.nullify`: deleting the state
    /// leaves the logs in place (with `schedule == nil`) so analytics such as
    /// retention rate and streak never silently change when cards are deleted.
    @Relationship(deleteRule: .nullify, inverse: \ReviewLog.schedule)
    var reviewLogs: [ReviewLog]? = []

    init(template: CardTemplate, startingEase: Double = 2.5, now: Date = .now) {
        self.id = UUID()
        self.templateKey = template.rawValue
        self.phaseRaw = SchedulePhase.new.rawValue
        self.easeFactor = startingEase
        self.intervalDays = 0
        self.dueDate = now
        self.createdAt = now
    }
}

// MARK: - Typed accessors

extension CardScheduleState {
    /// `nil` only if a future app version wrote a template this build does
    /// not understand; such states are left alone by `syncScheduleStates`
    /// callers until the app updates.
    var template: CardTemplate? { CardTemplate(rawValue: templateKey) }

    var phase: SchedulePhase {
        get { SchedulePhase(rawValue: phaseRaw) ?? .new }
        set { phaseRaw = newValue.rawValue }
    }

    var isNew: Bool { phase == .new }

    func isDue(at date: Date = .now) -> Bool {
        dueDate <= date
    }

    var allReviewLogs: [ReviewLog] { reviewLogs ?? [] }

    /// Deterministic "which duplicate wins" order, identical on every device:
    /// most reviewed, then most recently reviewed, then oldest, then UUID.
    /// Returns true if `lhs` should be kept in preference to `rhs`.
    static func isPreferred(_ lhs: CardScheduleState, over rhs: CardScheduleState) -> Bool {
        if lhs.totalReviews != rhs.totalReviews {
            return lhs.totalReviews > rhs.totalReviews
        }
        switch (lhs.lastReviewedAt, rhs.lastReviewedAt) {
        case let (l?, r?) where l != r: return l > r
        case (.some, .none): return true
        case (.none, .some): return false
        default: break
        }
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt < rhs.createdAt
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
