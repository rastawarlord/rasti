//
//  StudySessionModel.swift
//  Rasti
//
//  Drives one study session for one deck. It is the only place that connects
//  the pure SM2Scheduler to SwiftData: it builds the queue, applies a rating,
//  writes the ReviewLog and supports undo of the last answer.
//

import Foundation
import Observation
import SwiftData

struct QueueEntry: Identifiable {
    let id = UUID()
    let card: Flashcard
    let state: CardScheduleState
    let item: StudyItem
    let mode: StudyMode
}

@MainActor
@Observable
final class StudySessionModel {
    private(set) var queue: [QueueEntry] = []
    private(set) var index = 0
    private(set) var ratingCounts: [Rating: Int] = [:]
    private(set) var currentQuestion: MultipleChoiceQuestion?

    let deck: Deck
    /// Styles the session rotates through. One entry means a single style.
    let modes: [StudyMode]

    private let context: ModelContext
    private let scheduler: SM2Scheduler
    private let preferences: UserPreferences
    private var shownAt: Date
    private var lastAction: UndoRecord?

    /// Cards due within this many seconds are shown again in the same session.
    static let requeueWindowSeconds: Double = 20 * 60

    private struct UndoRecord {
        let entry: QueueEntry
        let before: SchedulingSnapshot
        let totalReviews: Int
        let lastReviewedAt: Date?
        let log: ReviewLog
        let requeued: Bool
        let rating: Rating
    }

    convenience init(deck: Deck, mode: StudyMode, preferences: UserPreferences, context: ModelContext, now: Date = .now) {
        self.init(deck: deck, modes: [mode], preferences: preferences, context: context, now: now)
    }

    init(deck: Deck, modes: [StudyMode], preferences: UserPreferences, context: ModelContext, now: Date = .now) {
        self.deck = deck
        self.modes = modes.isEmpty ? [.flip] : modes
        self.preferences = preferences
        self.context = context
        self.scheduler = SM2Scheduler(settings: preferences.schedulerSettings)
        self.shownAt = now
        buildQueue(now: now)
        prepareCurrent()
    }

    // MARK: - State

    var current: QueueEntry? { index < queue.count ? queue[index] : nil }
    var isFinished: Bool { current == nil }
    var answeredCount: Int { ratingCounts.values.reduce(0, +) }
    var remaining: Int { max(0, queue.count - index) }
    var progress: Double {
        let total = answeredCount + remaining
        return total == 0 ? 1 : Double(answeredCount) / Double(total)
    }
    var canUndo: Bool { lastAction != nil }
    /// Whether the current card is answered as multiple choice.
    var currentUsesQuiz: Bool {
        guard let style = current?.mode else { return false }
        return style == .multipleChoice || style == .quiz
    }

    var previewLabels: [Rating: String] {
        guard let current else { return [:] }
        return scheduler.previewLabels(for: current.state.snapshot)
    }

    // MARK: - Answering

    func answer(_ rating: Rating, now: Date = .now) {
        guard let entry = current else { return }
        let before = entry.state.snapshot
        let outcome = scheduler.answer(before, rating: rating, now: now)

        let log = ReviewLog(
            rating: rating,
            studyMode: entry.mode,
            template: entry.item.template,
            phaseBefore: before.phase,
            intervalBeforeDays: before.intervalDays,
            intervalAfterDays: outcome.snapshot.intervalDays,
            easeBefore: before.easeFactor,
            easeAfter: outcome.snapshot.easeFactor,
            answerDurationSeconds: max(0, now.timeIntervalSince(shownAt)),
            cardID: entry.card.id,
            deckID: deck.id,
            reviewedAt: now
        )
        context.insert(log)
        log.schedule = entry.state

        let priorTotal = entry.state.totalReviews
        let priorLast = entry.state.lastReviewedAt
        entry.state.snapshot = outcome.snapshot
        entry.state.totalReviews += 1
        entry.state.lastReviewedAt = now
        try? context.save()

        let requeue = outcome.waitSeconds < Self.requeueWindowSeconds
        if requeue {
            queue.append(QueueEntry(card: entry.card, state: entry.state, item: entry.item, mode: entry.mode))
        }
        ratingCounts[rating, default: 0] += 1
        lastAction = UndoRecord(entry: entry, before: before, totalReviews: priorTotal,
                                lastReviewedAt: priorLast, log: log, requeued: requeue, rating: rating)
        index += 1
        shownAt = now
        prepareCurrent()
    }

    /// Quiz helper: a correct pick counts as Good, a wrong one as Again.
    func answerQuiz(correct: Bool, now: Date = .now) {
        answer(correct ? .good : .again, now: now)
    }

    /// The next cards for a matching round, in queue order.
    func roundEntries(limit: Int) -> [QueueEntry] {
        guard index < queue.count, limit > 0 else { return [] }
        var round: [QueueEntry] = []
        for entry in queue[index...] {
            guard entry.mode == .matching, round.count < limit else { break }
            round.append(entry)
        }
        return round
    }

    /// Answers the next entries in queue order, one rating each. Undo steps
    /// back one rating at a time, including inside a round.
    func answerRound(_ ratings: [Rating], now: Date = .now) {
        for rating in ratings {
            guard !isFinished else { break }
            answer(rating, now: now)
        }
    }

    func undo() {
        guard let record = lastAction else { return }
        record.entry.state.snapshot = record.before
        record.entry.state.totalReviews = record.totalReviews
        record.entry.state.lastReviewedAt = record.lastReviewedAt
        context.delete(record.log)
        try? context.save()
        if record.requeued { queue.removeLast() }
        ratingCounts[record.rating, default: 0] -= 1
        if ratingCounts[record.rating] == 0 { ratingCounts[record.rating] = nil }
        index -= 1
        lastAction = nil
        shownAt = .now
        prepareCurrent()
    }

    // MARK: - Queue building

    private func buildQueue(now: Date) {
        var due: [QueueEntry] = []
        var fresh: [QueueEntry] = []

        for card in deck.allCards where !card.isSuspended {
            card.syncScheduleStates(in: context, startingEase: preferences.startingEase, now: now)
            let content = CardContent(id: card.id, type: card.cardType, front: card.front,
                                      back: card.back, hint: card.hint.isEmpty ? nil : card.hint)
            for item in CardItemResolver.items(for: content) {
                guard let state = card.scheduleState(for: item.template), state.isDue(at: now) else { continue }
                let style = modes[(due.count + fresh.count) % modes.count]
                let entry = QueueEntry(card: card, state: state, item: item, mode: style)
                if state.phase == .new { fresh.append(entry) } else { due.append(entry) }
            }
        }

        let dayStart = DeckStats.dayStart(for: now, dayStartHour: preferences.dayStartHour)
        let deckID = deck.id
        let logs = (try? context.fetch(FetchDescriptor<ReviewLog>(
            predicate: #Predicate { $0.deckID == deckID && $0.reviewedAt >= dayStart }
        ))) ?? []
        let newDone = logs.filter { $0.phaseBeforeRaw == SchedulePhase.new.rawValue }.count
        let reviewDone = logs.count - newDone
        let limits = preferences.dailyLimits

        due = order(due)
        fresh = order(fresh)
        if let allowed = DailyQuota.remaining(limit: limits.reviewsPerDay, completedToday: reviewDone) {
            due = Array(due.prefix(allowed))
        }
        if let allowed = DailyQuota.remaining(limit: limits.newCardsPerDay, completedToday: newDone) {
            fresh = Array(fresh.prefix(allowed))
        }
        queue = due + fresh
    }

    private func order(_ entries: [QueueEntry]) -> [QueueEntry] {
        switch preferences.cardOrder {
        case .dueDate: entries.sorted { $0.state.dueDate < $1.state.dueDate }
        case .random: entries.shuffled()
        case .created: entries.sorted { $0.card.createdAt < $1.card.createdAt }
        }
    }

    private func prepareCurrent() {
        guard currentUsesQuiz, let entry = current else { currentQuestion = nil; return }
        let siblings = deck.allCards
            .filter { $0.id != entry.card.id && !$0.isSuspended }
            .flatMap { card -> [String] in
                CardItemResolver.items(for: CardContent(id: card.id, type: card.cardType, front: card.front, back: card.back))
                    .map(\.answer)
            }
        var rng = SystemRandomNumberGenerator()
        currentQuestion = QuizEngine.multipleChoice(
            correctAnswer: entry.item.answer,
            customDistractors: entry.card.customDistractors,
            siblingAnswers: siblings,
            allowSiblingFill: entry.card.usesAutoDistractors,
            using: &rng
        )
    }
}
