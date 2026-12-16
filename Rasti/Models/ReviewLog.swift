//
//  ReviewLog.swift
//  Rasti
//
//  One immutable row per answer, in every study mode. It powers the
//  Summary tab (cards reviewed, retention, streak, forecast accuracy) and
//  lets a future scheduler (for example FSRS) be re-fitted from history.
//
//  Append-only is the most sync-friendly shape there is: two devices
//  studying offline each create *new* records, so CloudKit merges them with
//  no conflict at all. Contrast with `CardScheduleState`, where the latest
//  write wins.
//
//  Denormalised ids (`cardID`, `deckID`, `templateKey`) are copied in at
//  write time so history stays meaningful after the card, deck or schedule
//  state is deleted (the relationship is nullified, not cascaded).
//

import Foundation
import SwiftData

@Model
final class ReviewLog {
    var id: UUID = UUID()

    var reviewedAt: Date = Date.now

    /// Persisted raw `Rating` (1–4).
    var ratingRaw: Int = 3
    /// Persisted raw `StudyMode`.
    var studyModeRaw: String = "flip"
    /// Template that was answered ("fwd", "rev", "c2", …).
    var templateKey: String = "fwd"

    /// Snapshot of the schedule before and after this answer, so analytics
    /// and audits never have to replay the scheduler.
    var phaseBeforeRaw: String = "new"
    var intervalBeforeDays: Double = 0
    var intervalAfterDays: Double = 0
    var easeBefore: Double = 2.5
    var easeAfter: Double = 2.5

    /// Time from showing the prompt to answering, in seconds.
    var answerDurationSeconds: Double = 0

    /// Copied identity of the card and deck (see header).
    var cardID: UUID?
    var deckID: UUID?

    // MARK: Relationships

    /// Inverse declared on `CardScheduleState.reviewLogs` (nullify).
    var schedule: CardScheduleState?

    init(
        rating: Rating,
        studyMode: StudyMode,
        template: CardTemplate,
        phaseBefore: SchedulePhase,
        intervalBeforeDays: Double,
        intervalAfterDays: Double,
        easeBefore: Double,
        easeAfter: Double,
        answerDurationSeconds: Double = 0,
        cardID: UUID? = nil,
        deckID: UUID? = nil,
        reviewedAt: Date = .now
    ) {
        self.id = UUID()
        self.reviewedAt = reviewedAt
        self.ratingRaw = rating.rawValue
        self.studyModeRaw = studyMode.rawValue
        self.templateKey = template.rawValue
        self.phaseBeforeRaw = phaseBefore.rawValue
        self.intervalBeforeDays = intervalBeforeDays
        self.intervalAfterDays = intervalAfterDays
        self.easeBefore = easeBefore
        self.easeAfter = easeAfter
        self.answerDurationSeconds = answerDurationSeconds
        self.cardID = cardID
        self.deckID = deckID
    }
}

// MARK: - Typed accessors

extension ReviewLog {
    var rating: Rating { Rating(rawValue: ratingRaw) ?? .good }
    var studyMode: StudyMode { StudyMode(rawValue: studyModeRaw) ?? .flip }
    var template: CardTemplate? { CardTemplate(rawValue: templateKey) }
    var phaseBefore: SchedulePhase { SchedulePhase(rawValue: phaseBeforeRaw) ?? .new }

    /// Retention counts only answers to cards that were already in review:
    /// "did I remember something I had learned?"
    var countsTowardRetention: Bool { phaseBefore == .review }
}
