//
//  MatchingEngine.swift
//  Rasti
//
//  Pure logic for the Matching board: how many pairs per round, how the
//  tiles are shuffled, what counts as a match, and how a round's mistakes
//  turn into a rating. No UI, no SwiftData.
//

import Foundation

struct MatchPair: Equatable, Sendable {
    let id: UUID
    let prompt: String
    let answer: String
}

struct MatchTile: Identifiable, Equatable, Sendable {
    /// The pair this tile belongs to. Two tiles match when their ids are equal,
    /// so two cards with the same answer text stay distinct.
    let id: UUID
    let text: String
}

enum MatchingEngine {
    static let pairsPerRound = 4

    /// Pairs in the next round: up to `pairsPerRound`, never more than remain.
    static func roundSize(remaining: Int) -> Int {
        min(pairsPerRound, max(0, remaining))
    }

    /// Shuffled prompt and answer columns for one round.
    static func tiles<G: RandomNumberGenerator>(
        for pairs: [MatchPair],
        using rng: inout G
    ) -> (prompts: [MatchTile], answers: [MatchTile]) {
        let prompts = pairs.map { MatchTile(id: $0.id, text: $0.prompt) }.shuffled(using: &rng)
        let answers = pairs.map { MatchTile(id: $0.id, text: $0.answer) }.shuffled(using: &rng)
        return (prompts, answers)
    }

    static func isMatch(promptID: UUID, answerID: UUID) -> Bool {
        promptID == answerID
    }

    /// A pair answered with no wrong taps is Good; any wrong tap makes it Again.
    static func rating(mistakes: Int) -> Rating {
        mistakes == 0 ? .good : .again
    }
}
