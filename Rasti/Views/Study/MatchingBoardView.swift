//
//  MatchingBoardView.swift
//  Rasti
//
//  One round of the Matching board: tap a prompt, then its answer. A round
//  is rated when every pair is matched. Each pair is rated Good if it was
//  matched with no wrong taps, Again otherwise.
//

import SwiftUI

struct MatchingBoardView: View {
    let session: StudySessionModel
    let accent: Color

    @State private var entries: [QueueEntry] = []
    @State private var prompts: [MatchTile] = []
    @State private var answers: [MatchTile] = []
    @State private var selectedPrompt: UUID?
    @State private var matched: Set<UUID> = []
    @State private var mistakes: [UUID: Int] = [:]
    @State private var wrongTap: UUID?

    var body: some View {
        VStack(spacing: 14) {
            Text("Match each prompt with its answer")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 12) {
                column(prompts, isPrompt: true)
                column(answers, isPrompt: false)
            }

            if !entries.isEmpty, matched.count == entries.count {
                Button("Rate round") { rateRound() }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
            } else {
                let wrong = mistakes.values.reduce(0, +)
                Text("\(matched.count) of \(entries.count) matched · \(wrong) wrong")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: buildRound)
    }

    private func column(_ tiles: [MatchTile], isPrompt: Bool) -> some View {
        VStack(spacing: 8) {
            ForEach(tiles) { tile in
                let isDone = matched.contains(tile.id)
                Button {
                    tap(tile, isPrompt: isPrompt)
                } label: {
                    Text(tile.text)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .padding(8)
                        .background(background(for: tile, isPrompt: isPrompt, isDone: isDone),
                                    in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(border(for: tile, isPrompt: isPrompt, isDone: isDone), lineWidth: 1.5)
                        )
                }
                .buttonStyle(.plain)
                .disabled(isDone)
                .accessibilityLabel(tile.text)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func background(for tile: MatchTile, isPrompt: Bool, isDone: Bool) -> Color {
        if isDone { return .green.opacity(0.2) }
        if wrongTap == tile.id { return .red.opacity(0.2) }
        return Color.secondary.opacity(0.1)
    }

    private func border(for tile: MatchTile, isPrompt: Bool, isDone: Bool) -> Color {
        if isDone { return .green }
        if isPrompt, selectedPrompt == tile.id { return accent }
        return .clear
    }

    private func tap(_ tile: MatchTile, isPrompt: Bool) {
        if isPrompt {
            selectedPrompt = tile.id
            return
        }
        guard let chosen = selectedPrompt else { return }
        selectedPrompt = nil
        if MatchingEngine.isMatch(promptID: chosen, answerID: tile.id) {
            matched.insert(chosen)
        } else {
            mistakes[chosen, default: 0] += 1
            wrongTap = tile.id
        }
    }

    private func buildRound() {
        guard entries.isEmpty else { return }
        let size = MatchingEngine.roundSize(remaining: session.remaining)
        entries = session.roundEntries(limit: size)
        let pairs = entries.map {
            MatchPair(id: $0.id, prompt: $0.item.prompt, answer: $0.item.answer)
        }
        var rng = SystemRandomNumberGenerator()
        let tiles = MatchingEngine.tiles(for: pairs, using: &rng)
        prompts = tiles.prompts
        answers = tiles.answers
    }

    private func rateRound() {
        let ratings = entries.map { MatchingEngine.rating(mistakes: mistakes[$0.id, default: 0]) }
        session.answerRound(ratings)
    }
}
