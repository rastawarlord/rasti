//
//  DeckDetailView.swift
//  Rasti
//
//  One deck: its counts, the study entry point and the card list.
//

import SwiftData
import SwiftUI

struct DeckDetailView: View {
    let deck: Deck

    @Environment(\.modelContext) private var context
    @Query private var preferences: [UserPreferences]

    @State private var search = ""
    @State private var addingCard = false
    @State private var studyLaunch: StudyLaunch?
    @State private var selectedModes: Set<StudyMode> = [.flip]

    private var prefs: UserPreferences? { UserPreferences.canonical(among: preferences) }

    private var cards: [Flashcard] {
        let all = deck.allCards.sorted { $0.createdAt < $1.createdAt }
        guard !search.isEmpty else { return all }
        return all.filter {
            $0.front.localizedCaseInsensitiveContains(search) || $0.back.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        let counts = DeckStats.counts(for: deck)
        List {
            Section {
                HStack {
                    CountBadge(value: counts.new, label: "New", color: .blue)
                    CountBadge(value: counts.learning, label: "Learning", color: .orange)
                    CountBadge(value: counts.due, label: "Due", color: .green)
                    Spacer()
                    Text("\(deck.allCards.count) cards").foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Study styles")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(StudyMode.allCases) { style in
                        Toggle(style.displayName, isOn: Binding(
                            get: { selectedModes.contains(style) },
                            set: { on in
                                if on {
                                    selectedModes.insert(style)
                                } else if selectedModes.count > 1 {
                                    selectedModes.remove(style)
                                }
                            }
                        ))
                    }
                    Text("Pick one style, or several to mix them. Cards rotate through the chosen styles.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button {
                    guard let prefs else { return }
                    let ordered = StudyMode.allCases.filter { selectedModes.contains($0) }
                    studyLaunch = StudyLaunch(modes: ordered, prefs: prefs)
                } label: {
                    Label("Start Studying", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: deck.theme.accentHex))
                .disabled(counts.total == 0 || prefs == nil)
            }

            Section("Cards") {
                if cards.isEmpty {
                    Text(search.isEmpty ? "No cards yet. Tap + to add one." : "No matching cards.")
                        .foregroundStyle(.secondary)
                }
                ForEach(cards) { card in
                    NavigationLink {
                        CardEditorView(deck: deck, card: card)
                    } label: {
                        CardRow(card: card)
                    }
                }
                .onDelete(perform: delete)
            }
        }
        .navigationTitle(deck.name)
        .searchable(text: $search, prompt: "Search cards")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add Card", systemImage: "plus") { addingCard = true }
            }
            ToolbarItem(placement: .secondaryAction) {
                NavigationLink("Deck Settings") { DeckEditorView(deck: deck) }
            }
        }
        .sheet(isPresented: $addingCard) {
            NavigationStack {
                CardEditorView(deck: deck, card: nil)
            }
        }
        .fullScreenCover(item: $studyLaunch) { launch in
            StudyView(deck: deck, modes: launch.modes, preferences: launch.prefs)
        }
        .onAppear { if let prefs { selectedModes = [prefs.defaultStudyMode] } }
    }

    private func delete(_ offsets: IndexSet) {
        for index in offsets { context.delete(cards[index]) }
        try? context.save()
    }
}

struct StudyLaunch: Identifiable {
    let id = UUID()
    let modes: [StudyMode]
    let prefs: UserPreferences
}

struct CardRow: View {
    let card: Flashcard

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(card.front.isEmpty ? "(empty)" : card.front)
                    .font(.body)
                    .lineLimit(2)
                if card.isSuspended {
                    Image(systemName: "pause.circle").foregroundStyle(.secondary)
                }
            }
            Text(card.cardType.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
