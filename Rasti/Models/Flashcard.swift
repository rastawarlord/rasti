//
//  Flashcard.swift
//  Rasti
//
//  The *content* of a card ("note" in Anki terms): prompt, answer, hint,
//  notes, tags and multiple-choice distractors. Scheduling progress is NOT
//  stored here. It lives in one `CardScheduleState` per template, so a
//  reversible card has two independent progress records and a cloze note
//  with c1…c3 has three.
//
//  Field usage per card type:
//  | type           | front                     | back                 |
//  |----------------|---------------------------|----------------------|
//  | basic          | prompt                    | answer               |
//  | reversible     | side A                    | side B               |
//  | cloze          | text with {{cN::…}} marks | optional extra info  |
//  | multipleChoice | question                  | correct answer       |
//

import Foundation
import SwiftData

@Model
final class Flashcard {
    var id: UUID = UUID()

    /// Persisted raw `CardType`. Use `cardType` instead.
    var cardTypeRaw: String = "basic"

    var front: String = ""
    var back: String = ""
    /// Optional hint shown on demand (or automatically, per preferences).
    var hint: String = ""
    /// Free-form notes shown after reveal.
    var notes: String = ""
    /// Stored as a String array (an encoded blob in CloudKit). Tags are only
    /// ever filtered in memory, so we don't pay for a Tag entity and its
    /// many-to-many join records, which sync poorly.
    var tags: [String] = []

    /// Wrong answers written by the user for multiple-choice cards.
    var customDistractors: [String] = []
    /// If true, the quiz engine fills missing distractors from sibling cards.
    var usesAutoDistractors: Bool = true

    /// Suspended cards keep their history but never appear in sessions.
    var isSuspended: Bool = false

    var createdAt: Date = Date.now
    var modifiedAt: Date = Date.now

    // MARK: Relationships

    /// Optional because CloudKit requires every relationship to be optional
    /// (records can arrive in any order during sync, so a card can briefly
    /// exist before its deck). The inverse is declared on `Deck.cards`.
    var deck: Deck?

    /// One state per template. Cascade: deleting the card deletes its
    /// scheduling state; the review logs survive (see `ReviewLog`).
    @Relationship(deleteRule: .cascade, inverse: \CardScheduleState.card)
    var scheduleStates: [CardScheduleState]? = []

    init(
        type: CardType = .basic,
        front: String = "",
        back: String = "",
        hint: String = "",
        notes: String = "",
        tags: [String] = [],
        customDistractors: [String] = [],
        usesAutoDistractors: Bool = true,
        now: Date = .now
    ) {
        self.id = UUID()
        self.cardTypeRaw = type.rawValue
        self.front = front
        self.back = back
        self.hint = hint
        self.notes = notes
        self.tags = tags
        self.customDistractors = customDistractors
        self.usesAutoDistractors = usesAutoDistractors
        self.createdAt = now
        self.modifiedAt = now
    }
}

// MARK: - Typed accessors

extension Flashcard {
    var cardType: CardType {
        get { CardType(rawValue: cardTypeRaw) ?? .basic }
        set { cardTypeRaw = newValue.rawValue }
    }

    var allScheduleStates: [CardScheduleState] { scheduleStates ?? [] }

    /// The templates this card *should* have, derived from its type and text.
    var expectedTemplates: Set<CardTemplate> {
        switch cardType {
        case .basic, .multipleChoice:
            return [.forward]
        case .reversible:
            return [.forward, .reverse]
        case .cloze:
            return Set(ClozeParser.ordinals(in: front).map(CardTemplate.cloze))
        }
    }

    func scheduleState(for template: CardTemplate) -> CardScheduleState? {
        allScheduleStates.first { $0.templateKey == template.rawValue }
    }

    func touch(_ now: Date = .now) {
        modifiedAt = now
    }
}

// MARK: - Schedule-state reconciliation

/// What `syncScheduleStates` changed. Returned mainly for tests and logging.
struct ScheduleSyncResult: Equatable, Sendable {
    var inserted: [CardTemplate] = []
    var removedObsolete: [CardTemplate] = []
    var removedDuplicates: Int = 0

    var changedAnything: Bool {
        !inserted.isEmpty || !removedObsolete.isEmpty || removedDuplicates > 0
    }
}

extension Flashcard {
    /// Makes `scheduleStates` match `expectedTemplates`. Call after creating a
    /// card, after editing its type or cloze text, and after a CloudKit import.
    ///
    /// 1. Inserts a fresh `new` state for each missing template, so a new
    ///    `{{c4::…}}` starts at zero without touching c1–c3.
    /// 2. Deletes states whose template no longer exists (cloze group removed,
    ///    reversible → basic). Their `ReviewLog`s survive with `schedule = nil`.
    /// 3. Collapses duplicates. CloudKit has no unique constraints, so two
    ///    offline devices can each create the "fwd" state of the same card.
    ///    Every device picks the same winner (`CardScheduleState.isPreferred(_:over:)`
    ///    is a deterministic total order), so they never delete each other's
    ///    survivor.
    @discardableResult
    func syncScheduleStates(
        in context: ModelContext,
        startingEase: Double = SchedulerSettings.default.startingEase,
        now: Date = .now
    ) -> ScheduleSyncResult {
        var result = ScheduleSyncResult()
        let expected = expectedTemplates
        let grouped = Dictionary(grouping: allScheduleStates, by: \.templateKey)

        for (key, states) in grouped {
            let template = CardTemplate(rawValue: key)
            if let template, expected.contains(template) {
                guard states.count > 1 else { continue }
                let ranked = states.sorted { CardScheduleState.isPreferred($0, over: $1) }
                for loser in ranked.dropFirst() {
                    context.delete(loser)
                    result.removedDuplicates += 1
                }
            } else {
                for state in states {
                    context.delete(state)
                }
                if let template { result.removedObsolete.append(template) }
            }
        }

        for template in expected.sorted() where grouped[template.rawValue] == nil {
            let state = CardScheduleState(template: template, startingEase: startingEase, now: now)
            context.insert(state)
            state.card = self
            result.inserted.append(template)
        }

        result.removedObsolete.sort()
        return result
    }
}
