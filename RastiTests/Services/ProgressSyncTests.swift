//
//  ProgressSyncTests.swift
//  RastiTests
//
//  Progress backup and restore: IDs survive, no duplicates, no restore into a
//  non-empty store, and no overwrite of newer progress.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Progress sync")
@MainActor
struct ProgressSyncTests {
    let now = TestClock.reference

    /// One deck, one card, one schedule state and one review log, all linked.
    private func seed(_ context: ModelContext) -> (deck: Deck, card: Flashcard, state: CardScheduleState) {
        let deck = Deck(name: "Deck A", now: now)
        context.insert(deck)
        let card = Flashcard(front: "q", back: "a", now: now)
        card.deck = deck
        context.insert(card)
        let state = CardScheduleState(template: .forward, now: now)
        state.card = card
        state.totalReviews = 3
        context.insert(state)
        let log = ReviewLog(
            rating: .good, studyMode: .flip, template: .forward, phaseBefore: .review,
            intervalBeforeDays: 1, intervalAfterDays: 3, easeBefore: 2.5, easeAfter: 2.6,
            answerDurationSeconds: 8, cardID: card.id, deckID: deck.id, reviewedAt: now
        )
        log.schedule = state
        context.insert(log)
        try? context.save()
        return (deck, card, state)
    }

    @Test("Backup then restore into an empty store keeps every ID and link")
    func roundTrip() throws {
        let source = TestStore()
        let made = seed(source.context)
        let document = try ProgressSync.makeDocument(context: source.context, now: now)
        let data = try ProgressSync.encoder().encode(document)

        let target = TestStore()
        let decoded = try ProgressSync.decoder().decode(ProgressSync.Document.self, from: data)
        let outcome = try ProgressSync.restore(decoded, into: target.context)

        #expect(outcome == .restored(decks: 1, cards: 1, logs: 1))
        let decks = try target.context.fetch(FetchDescriptor<Deck>())
        #expect(decks.map(\.id) == [made.deck.id])
        let logs = try target.context.fetch(FetchDescriptor<ReviewLog>())
        #expect(logs.first?.cardID == made.card.id)
        #expect(logs.first?.deckID == made.deck.id)
        #expect(logs.first?.schedule?.id == made.state.id)
        #expect(logs.first?.schedule?.totalReviews == 3)
    }

    @Test("Restoring twice does not duplicate anything")
    func restoreTwice() throws {
        let source = TestStore()
        seed(source.context)
        let document = try ProgressSync.makeDocument(context: source.context, now: now)

        let target = TestStore()
        _ = try ProgressSync.restore(document, into: target.context)
        let second = try ProgressSync.restore(document, into: target.context)

        #expect(second == .notEmpty)
        #expect(try target.count(Deck.self) == 1)
        #expect(try target.count(Flashcard.self) == 1)
        #expect(try target.count(ReviewLog.self) == 1)
    }

    @Test("A store that already has decks is never overwritten by a restore")
    func noRestoreIntoNonEmpty() throws {
        let source = TestStore()
        seed(source.context)
        let document = try ProgressSync.makeDocument(context: source.context, now: now)

        let target = TestStore()
        target.context.insert(Deck(name: "Local only", now: now))
        try target.context.save()

        let outcome = try ProgressSync.restore(document, into: target.context)

        #expect(outcome == .notEmpty)
        #expect(try target.count(Deck.self) == 1)
        #expect(try target.count(ReviewLog.self) == 0)
    }

    @Test("A document in another format is refused")
    func badFormat() throws {
        let source = TestStore()
        seed(source.context)
        let good = try ProgressSync.makeDocument(context: source.context, now: now)
        let wrong = ProgressSync.Document(format: "something-else", version: good.version, savedAt: now,
                                          summary: good.summary, decks: good.decks, logs: good.logs)
        #expect(throws: ProgressSync.ProgressSyncError.self) {
            try ProgressSync.restore(wrong, into: TestStore().context)
        }
    }

    @Test("Upload when there is no remote copy")
    func uploadWhenNoRemote() {
        let local = summary(latest: now, logs: 5)
        #expect(ProgressSync.decide(local: local, remote: nil) == .upload)
    }

    @Test("Skip when the remote copy has newer activity")
    func skipNewerRemote() {
        let local = summary(latest: now, logs: 5)
        let remote = summary(latest: now.addingTimeInterval(3600), logs: 5)
        #expect(ProgressSync.decide(local: local, remote: remote) == .skipRemoteNewer)
    }

    @Test("Skip when the remote copy has more reviews, even if this device looks newer")
    func skipMoreRemoteReviews() {
        let local = summary(latest: now.addingTimeInterval(3600), logs: 4)
        let remote = summary(latest: now, logs: 9)
        #expect(ProgressSync.decide(local: local, remote: remote) == .skipRemoteNewer)
    }

    @Test("Upload when this device is newer and has at least as many reviews")
    func uploadWhenLocalNewer() {
        let local = summary(latest: now.addingTimeInterval(3600), logs: 9)
        let remote = summary(latest: now, logs: 9)
        #expect(ProgressSync.decide(local: local, remote: remote) == .upload)
    }

    private func summary(latest: Date, logs: Int) -> ProgressSync.Summary {
        ProgressSync.Summary(latestActivity: latest, deckCount: 1, cardCount: 1, logCount: logs)
    }
}
