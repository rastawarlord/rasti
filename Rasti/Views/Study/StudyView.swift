//
//  StudyView.swift
//  Rasti
//
//  Full-screen study session. Supports Classic Flip (4 rating buttons),
//  Swipe (drag to rate), and Multiple Choice / Quiz. All three feed the same
//  StudySessionModel, so the schedule is identical whichever way you study.
//

import SwiftData
import SwiftUI

struct StudyView: View {
    let deck: Deck
    let modes: [StudyMode]
    let preferences: UserPreferences

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var session: StudySessionModel?
    @State private var revealed = false
    @State private var picked: Int?
    @State private var summaryDone = false
    @State private var drag: CGSize = .zero

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let session {
                    ProgressView(value: session.progress)
                        .tint(Color(hex: deck.theme.accentHex))

                    if session.isFinished {
                        finished(session)
                    } else if let entry = session.current {
                        Text("\(session.remaining) left")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        if session.currentUsesQuiz {
                            quiz(session, entry: entry)
                        } else if entry.mode == .matching {
                            MatchingBoardView(session: session, accent: Color(hex: deck.theme.accentHex))
                                .id(session.index)
                        } else if entry.mode == .swipe {
                            swipe(session, entry: entry)
                        } else {
                            flip(session, entry: entry)
                        }
                    }
                } else {
                    ContentUnavailableView("Nothing to study", systemImage: "checkmark.seal")
                }
                Spacer(minLength: 0)
            }
            .padding()
            .navigationTitle(deck.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Undo", systemImage: "arrow.uturn.backward") {
                        session?.undo()
                        revealed = false
                        picked = nil
                        summaryDone = false
                    }
                    .disabled(session?.canUndo != true)
                }
            }
            .onAppear {
                if session == nil {
                    session = StudySessionModel(deck: deck, modes: modes, preferences: preferences, context: context)
                }
            }
        }
    }

    // MARK: - Classic flip

    private func flip(_ session: StudySessionModel, entry: QueueEntry) -> some View {
        VStack(spacing: 16) {
            CardFace(
                text: revealed ? entry.item.answer : entry.item.prompt,
                caption: revealed ? "Answer" : "Question",
                hint: !revealed && preferences.autoShowsHints ? entry.item.hint : nil,
                accent: Color(hex: deck.theme.accentHex)
            )
            .onTapGesture {
                withAnimation(.spring(duration: 0.4)) { revealed.toggle() }
            }
            .accessibilityHint("Tap to flip")

            if revealed {
                ratingButtons(session)
            } else {
                Button("Show Answer") {
                    withAnimation(.spring(duration: 0.4)) { revealed = true }
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func ratingButtons(_ session: StudySessionModel) -> some View {
        let labels = session.previewLabels
        return HStack(spacing: 8) {
            ForEach(Rating.allCases) { rating in
                Button {
                    answer(rating, session: session)
                } label: {
                    VStack(spacing: 2) {
                        Text(rating.displayName).font(.subheadline.weight(.semibold))
                        if preferences.showsIntervalPreviews, let label = labels[rating] {
                            Text(label).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
                .tint(color(for: rating))
            }
        }
    }

    // MARK: - Swipe

    private func swipe(_ session: StudySessionModel, entry: QueueEntry) -> some View {
        let direction = swipeDirection(for: drag)
        return VStack(spacing: 16) {
            CardFace(
                text: revealed ? entry.item.answer : entry.item.prompt,
                caption: revealed ? "Answer" : "Tap to reveal",
                hint: nil,
                accent: Color(hex: deck.theme.accentHex)
            )
            .rotationEffect(.degrees(Double(drag.width) / 20))
            .offset(drag)
            .overlay(alignment: .center) {
                if let direction, revealed {
                    Text(preferences.rating(for: direction).displayName.uppercased())
                        .font(.title.weight(.heavy))
                        .foregroundStyle(color(for: preferences.rating(for: direction)))
                        .padding(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(lineWidth: 3))
                        .rotationEffect(.degrees(-12))
                }
            }
            .onTapGesture {
                withAnimation(.spring(duration: 0.4)) { revealed = true }
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        guard revealed, preferences.swipeGesturesEnabled else { return }
                        drag = value.translation
                    }
                    .onEnded { value in
                        guard revealed, preferences.swipeGesturesEnabled else { return }
                        let final = value.translation
                        if let direction = swipeDirection(for: final), abs(final.width) + abs(final.height) > 120 {
                            answer(preferences.rating(for: direction), session: session)
                        }
                        withAnimation(.spring) { drag = .zero }
                    }
            )

            Text(revealed ? "Swipe: left Again · down Hard · right Good · up Easy" : "Tap the card to reveal the answer")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .onChange(of: session.index) { _, _ in
            revealed = false
            drag = .zero
        }
    }

    private func swipeDirection(for offset: CGSize) -> SwipeDirection? {
        let threshold: CGFloat = 40
        guard abs(offset.width) > threshold || abs(offset.height) > threshold else { return nil }
        if abs(offset.width) > abs(offset.height) {
            return offset.width < 0 ? .left : .right
        }
        return offset.height < 0 ? .up : .down
    }

    // MARK: - Multiple choice

    private func quiz(_ session: StudySessionModel, entry: QueueEntry) -> some View {
        let showSummary = entry.card.cardType == .cloze && !entry.card.back.isEmpty && !summaryDone
        return Group {
            if showSummary {
                CardFace(text: entry.card.back, caption: "Summary", hint: nil,
                         accent: Color(hex: deck.theme.accentHex))
                Button("Flip to question") {
                    withAnimation(.spring(duration: 0.4)) { summaryDone = true }
                }
                .buttonStyle(.borderedProminent)
            } else {
                quizQuestion(session, entry: entry)
            }
        }
    }

    private func quizQuestion(_ session: StudySessionModel, entry: QueueEntry) -> some View {
        VStack(spacing: 14) {
            CardFace(text: entry.item.prompt, caption: "Choose the answer", hint: nil,
                     accent: Color(hex: deck.theme.accentHex))
            if let question = session.currentQuestion {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    Button {
                        guard picked == nil else { return }
                        picked = index
                    } label: {
                        HStack {
                            Text(option.text).multilineTextAlignment(.leading)
                            Spacer()
                            if let picked, option.isCorrect {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            } else if picked == index {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
            if picked != nil {
                Button("Continue") {
                    let correct = session.currentQuestion?.options[picked ?? 0].isCorrect ?? false
                    session.answerQuiz(correct: correct)
                    picked = nil
                    summaryDone = false
                    revealed = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: - Finished

    private func finished(_ session: StudySessionModel) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 52))
                .foregroundStyle(.green)
            Text("Session complete").font(.title2.weight(.semibold))
            Text("\(session.answeredCount) answered")
                .foregroundStyle(.secondary)
            HStack {
                ForEach(Rating.allCases) { rating in
                    VStack {
                        Text("\(session.ratingCounts[rating] ?? 0)").font(.headline.monospacedDigit())
                        Text(rating.displayName).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
        .padding(.top, 40)
    }

    // MARK: - Helpers

    private func answer(_ rating: Rating, session: StudySessionModel) {
        session.answer(rating)
        if preferences.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        revealed = false
    }

    private func color(for rating: Rating) -> Color {
        switch rating {
        case .again: .red
        case .hard: .orange
        case .good: .green
        case .easy: .blue
        }
    }
}

private struct CardFace: View {
    let text: String
    let caption: String
    let hint: String?
    let accent: Color

    var body: some View {
        VStack(spacing: 12) {
            Text(caption.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
            Text(text)
                .font(.title3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 160)
            if let hint {
                Text("Hint: \(hint)").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(accent.opacity(0.5), lineWidth: 1.5))
    }
}
