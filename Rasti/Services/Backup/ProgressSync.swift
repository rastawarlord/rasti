//
//  ProgressSync.swift
//  Rasti
//
//  Keeps study progress safe: decks, cards, schedule states and every review log,
//  saved to the PRIVATE GitHub backup repo as one JSON file.
//
//  - Backup: runs on launch, after a deck backup, and from the Back up button.
//    It uploads only when the content changed, and only to a repo GitHub reports
//    as private. It never writes to the public `rasti` repo.
//  - Restore: runs on launch only when the store has no decks and no reviews
//    (a fresh install). It keeps the original UUIDs, so review logs still point
//    at the right cards and decks.
//  - Never overwrite newer data: an upload is skipped when the remote copy has
//    newer activity, or more reviews, than this device.
//  - Restore runs before any bundled seeds, so seeded decks match restored ones
//    by name and nothing is duplicated. (The app ships no seeds now.)
//

import Foundation
import SwiftData

enum ProgressSync {
    static let path = "progress/rasti-progress.json"
    static let format = "rasti-progress"
    static let version = 1
    /// The Contents API takes files up to about 1 MB. Stay under it with margin.
    static let maxUploadBytes = 900_000
    static let fingerprintKey = "progress.lastUploadFingerprint"

    // MARK: Document

    struct Summary: Codable, Sendable, Equatable {
        let latestActivity: Date
        let deckCount: Int
        let cardCount: Int
        let logCount: Int
    }

    struct Document: Codable, Sendable {
        let format: String
        let version: Int
        let savedAt: Date
        let summary: Summary
        let decks: [ProgressDeck]
        let logs: [ProgressLog]
    }

    struct ProgressDeck: Codable, Sendable {
        let id: UUID
        let name: String
        let description: String
        let createdAt: Date
        let modifiedAt: Date
        let sortOrder: Int
        let isArchived: Bool
        let accentHex: String
        let badgeHex: String
        let surfaceStyleRaw: String
        let cards: [ProgressCard]
    }

    struct ProgressCard: Codable, Sendable {
        let id: UUID
        let typeRaw: String
        let front: String
        let back: String
        let hint: String
        let notes: String
        let tags: [String]
        let customDistractors: [String]
        let usesAutoDistractors: Bool
        let isSuspended: Bool
        let createdAt: Date
        let modifiedAt: Date
        let states: [ProgressState]
    }

    struct ProgressState: Codable, Sendable {
        let id: UUID
        let templateKey: String
        let phaseRaw: String
        let easeFactor: Double
        let intervalDays: Double
        let dueDate: Date
        let learningStepIndex: Int
        let repetitions: Int
        let lapses: Int
        let totalReviews: Int
        let lastReviewedAt: Date?
        let createdAt: Date
    }

    struct ProgressLog: Codable, Sendable {
        let id: UUID
        let reviewedAt: Date
        let ratingRaw: Int
        let studyModeRaw: String
        let templateKey: String
        let phaseBeforeRaw: String
        let intervalBeforeDays: Double
        let intervalAfterDays: Double
        let easeBefore: Double
        let easeAfter: Double
        let answerDurationSeconds: Double
        let cardID: UUID?
        let deckID: UUID?
        let scheduleID: UUID?
    }

    // MARK: Outcomes

    enum RestoreOutcome: Equatable {
        case notEmpty
        case noToken
        case noBackup
        case restored(decks: Int, cards: Int, logs: Int)
        case failed(String)
    }

    enum BackupOutcome: Equatable {
        case noToken
        case unchanged
        case uploaded(Summary)
        case skippedRemoteNewer(Summary)
        case failed(String)
    }

    enum UploadDecision: Equatable {
        case upload
        case skipRemoteNewer
    }

    enum ProgressSyncError: LocalizedError {
        case repoNotPrivate
        case tooLarge(Int)
        case badFormat
        case remoteUnreadable

        var errorDescription: String? {
            switch self {
            case .repoNotPrivate:
                "The backup repository is not private, so progress was not uploaded."
            case .tooLarge(let bytes):
                "The progress file is \(bytes / 1000) KB, over the 900 KB limit of the GitHub contents API. Progress was not uploaded."
            case .badFormat:
                "The progress backup is not in a format this version of Rasti can read."
            case .remoteUnreadable:
                "The progress file in the backup repo could not be read, so nothing was overwritten."
            }
        }
    }

    // MARK: Pure decision (tested)

    /// Upload unless the remote copy is newer or has more reviews than this device.
    nonisolated static func decide(local: Summary, remote: Summary?) -> UploadDecision {
        guard let remote else { return .upload }
        if local.latestActivity >= remote.latestActivity && local.logCount >= remote.logCount {
            return .upload
        }
        return .skipRemoteNewer
    }

    nonisolated static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .deferredToDate
        return encoder
    }

    nonisolated static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        return decoder
    }

    // MARK: Export

    @MainActor
    static func makeDocument(context: ModelContext, now: Date = .now) throws -> Document {
        let decks = try context.fetch(FetchDescriptor<Deck>(sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.name)]))
        let cards = try context.fetch(FetchDescriptor<Flashcard>())
        let logs = try context.fetch(FetchDescriptor<ReviewLog>(sortBy: [SortDescriptor(\.reviewedAt)]))

        var cardsByDeck: [UUID: [Flashcard]] = [:]
        for card in cards {
            guard let deckID = card.deck?.id else { continue }
            cardsByDeck[deckID, default: []].append(card)
        }

        var activity = logs.map(\.reviewedAt).max() ?? .distantPast
        for deck in decks { activity = max(activity, deck.modifiedAt) }
        for card in cards { activity = max(activity, card.modifiedAt) }

        let progressDecks = decks.map { deck in
            ProgressDeck(
                id: deck.id, name: deck.name, description: deck.deckDescription,
                createdAt: deck.createdAt, modifiedAt: deck.modifiedAt,
                sortOrder: deck.sortOrder, isArchived: deck.isArchived,
                accentHex: deck.themeAccentHex, badgeHex: deck.themeBadgeHex,
                surfaceStyleRaw: deck.themeSurfaceStyleRaw,
                cards: (cardsByDeck[deck.id] ?? []).map { card in
                    ProgressCard(
                        id: card.id, typeRaw: card.cardTypeRaw, front: card.front, back: card.back,
                        hint: card.hint, notes: card.notes, tags: card.tags,
                        customDistractors: card.customDistractors,
                        usesAutoDistractors: card.usesAutoDistractors,
                        isSuspended: card.isSuspended, createdAt: card.createdAt, modifiedAt: card.modifiedAt,
                        states: card.allScheduleStates.map { state in
                            ProgressState(
                                id: state.id, templateKey: state.templateKey, phaseRaw: state.phaseRaw,
                                easeFactor: state.easeFactor, intervalDays: state.intervalDays,
                                dueDate: state.dueDate, learningStepIndex: state.learningStepIndex,
                                repetitions: state.repetitions, lapses: state.lapses,
                                totalReviews: state.totalReviews, lastReviewedAt: state.lastReviewedAt,
                                createdAt: state.createdAt
                            )
                        }
                    )
                }
            )
        }

        let progressLogs = logs.map { log in
            ProgressLog(
                id: log.id, reviewedAt: log.reviewedAt, ratingRaw: log.ratingRaw,
                studyModeRaw: log.studyModeRaw, templateKey: log.templateKey,
                phaseBeforeRaw: log.phaseBeforeRaw, intervalBeforeDays: log.intervalBeforeDays,
                intervalAfterDays: log.intervalAfterDays, easeBefore: log.easeBefore,
                easeAfter: log.easeAfter, answerDurationSeconds: log.answerDurationSeconds,
                cardID: log.cardID, deckID: log.deckID, scheduleID: log.schedule?.id
            )
        }

        let summary = Summary(
            latestActivity: activity,
            deckCount: decks.count,
            cardCount: cards.count,
            logCount: logs.count
        )
        return Document(format: format, version: version, savedAt: now,
                        summary: summary, decks: progressDecks, logs: progressLogs)
    }

    // MARK: Restore

    @MainActor
    static func isStoreEmpty(_ context: ModelContext) throws -> Bool {
        try context.fetchCount(FetchDescriptor<Deck>()) == 0
            && context.fetchCount(FetchDescriptor<ReviewLog>()) == 0
    }

    /// Rebuilds decks, cards, schedule states and logs with their original ids.
    /// Refuses to run unless the store is empty, so it can never duplicate or overwrite.
    @MainActor
    static func restore(_ document: Document, into context: ModelContext) throws -> RestoreOutcome {
        guard document.format == format, document.version == version else { throw ProgressSyncError.badFormat }
        guard try isStoreEmpty(context) else { return .notEmpty }

        var statesByID: [UUID: CardScheduleState] = [:]
        var cardCount = 0

        for pd in document.decks {
            let deck = Deck(name: pd.name, deckDescription: pd.description, sortOrder: pd.sortOrder, now: pd.createdAt)
            deck.id = pd.id
            deck.modifiedAt = pd.modifiedAt
            deck.isArchived = pd.isArchived
            deck.themeAccentHex = pd.accentHex
            deck.themeBadgeHex = pd.badgeHex
            deck.themeSurfaceStyleRaw = pd.surfaceStyleRaw
            context.insert(deck)

            for pc in pd.cards {
                let card = Flashcard(
                    type: CardType(rawValue: pc.typeRaw) ?? .basic,
                    front: pc.front, back: pc.back, hint: pc.hint, notes: pc.notes,
                    tags: pc.tags, customDistractors: pc.customDistractors,
                    usesAutoDistractors: pc.usesAutoDistractors, now: pc.createdAt
                )
                card.id = pc.id
                card.isSuspended = pc.isSuspended
                card.modifiedAt = pc.modifiedAt
                card.deck = deck
                context.insert(card)
                cardCount += 1

                for ps in pc.states {
                    let state = CardScheduleState(
                        template: CardTemplate(rawValue: ps.templateKey) ?? .forward,
                        startingEase: ps.easeFactor, now: ps.createdAt
                    )
                    state.id = ps.id
                    state.phaseRaw = ps.phaseRaw
                    state.easeFactor = ps.easeFactor
                    state.intervalDays = ps.intervalDays
                    state.dueDate = ps.dueDate
                    state.learningStepIndex = ps.learningStepIndex
                    state.repetitions = ps.repetitions
                    state.lapses = ps.lapses
                    state.totalReviews = ps.totalReviews
                    state.lastReviewedAt = ps.lastReviewedAt
                    state.card = card
                    context.insert(state)
                    statesByID[ps.id] = state
                }
            }
        }

        for pl in document.logs {
            let log = ReviewLog(
                rating: Rating(rawValue: pl.ratingRaw) ?? .good,
                studyMode: StudyMode(rawValue: pl.studyModeRaw) ?? .flip,
                template: CardTemplate(rawValue: pl.templateKey) ?? .forward,
                phaseBefore: SchedulePhase(rawValue: pl.phaseBeforeRaw) ?? .new,
                intervalBeforeDays: pl.intervalBeforeDays,
                intervalAfterDays: pl.intervalAfterDays,
                easeBefore: pl.easeBefore,
                easeAfter: pl.easeAfter,
                answerDurationSeconds: pl.answerDurationSeconds,
                cardID: pl.cardID,
                deckID: pl.deckID,
                reviewedAt: pl.reviewedAt
            )
            log.id = pl.id
            log.schedule = pl.scheduleID.flatMap { statesByID[$0] }
            context.insert(log)
        }

        try context.save()
        return .restored(decks: document.decks.count, cards: cardCount, logs: document.logs.count)
    }

    // MARK: Network (no SwiftData objects cross these)

    nonisolated static func fetchRemote(owner: String, repo: String, token: String) async throws -> Data? {
        try await GitHubBackup(owner: owner, repo: repo, path: path).downloadRaw(token: token)
    }

    /// Uploads one progress file after the guards: private repo, size limit, and no overwrite of newer data.
    nonisolated static func upload(data: Data, summary: Summary, owner: String, repo: String,
                                   token: String, stamp: String) async throws -> BackupOutcome {
        guard data.count <= maxUploadBytes else { throw ProgressSyncError.tooLarge(data.count) }
        let github = GitHubBackup(owner: owner, repo: repo, path: path)
        guard try await github.isPrivate(token: token) else { throw ProgressSyncError.repoNotPrivate }

        var remoteSummary: Summary?
        if let remoteData = try await github.downloadRaw(token: token) {
            guard let remote = try? decoder().decode(Document.self, from: remoteData) else {
                throw ProgressSyncError.remoteUnreadable
            }
            remoteSummary = remote.summary
        }
        if decide(local: summary, remote: remoteSummary) == .skipRemoteNewer, let remoteSummary {
            return .skippedRemoteNewer(remoteSummary)
        }
        try await github.upload(data, token: token, message: "Rasti progress \(stamp)")
        return .uploaded(summary)
    }

    // MARK: Entry points

    /// Fresh install only: restore from the private backup when the store is empty.
    @MainActor
    static func restoreIfEmpty(container: ModelContainer) async -> RestoreOutcome {
        let context = container.mainContext
        do {
            guard try isStoreEmpty(context) else { return .notEmpty }
        } catch {
            return .failed(error.localizedDescription)
        }
        guard let token = KeychainStore.read(account: GitHubBackup.tokenAccount) else { return .noToken }
        let (owner, repo) = backupTarget()
        do {
            guard let data = try await fetchRemote(owner: owner, repo: repo, token: token) else {
                return .noBackup
            }
            let document = try decoder().decode(Document.self, from: data)
            return try restore(document, into: context)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Saves progress if it changed since the last upload.
    @MainActor
    static func backupNow(container: ModelContainer, now: Date = .now) async -> BackupOutcome {
        guard let token = KeychainStore.read(account: GitHubBackup.tokenAccount) else { return .noToken }
        let (owner, repo) = backupTarget()
        do {
            let document = try makeDocument(context: container.mainContext, now: now)
            let fingerprint = "\(owner)/\(repo)|\(document.summary.latestActivity.timeIntervalSince1970)|\(document.summary.deckCount)|\(document.summary.cardCount)|\(document.summary.logCount)"
            if UserDefaults.standard.string(forKey: fingerprintKey) == fingerprint { return .unchanged }
            let data = try encoder().encode(document)
            let stamp = now.formatted(date: .abbreviated, time: .shortened)
            let outcome = try await upload(data: data, summary: document.summary, owner: owner,
                                           repo: repo, token: token, stamp: stamp)
            if case .uploaded = outcome {
                UserDefaults.standard.set(fingerprint, forKey: fingerprintKey)
            }
            return outcome
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    @MainActor
    static func backupTarget() -> (owner: String, repo: String) {
        let defaults = UserDefaults.standard
        let owner = (defaults.string(forKey: "github.owner") ?? "rastawarlord").trimmingCharacters(in: .whitespaces)
        let repo = (defaults.string(forKey: "github.repo") ?? "rasti-decks").trimmingCharacters(in: .whitespaces)
        return (owner, repo)
    }
}
