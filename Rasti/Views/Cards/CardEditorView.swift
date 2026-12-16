//
//  CardEditorView.swift
//  Rasti
//
//  Create or edit one card. The fields shown depend on the card type.
//

import SwiftData
import SwiftUI

struct CardEditorView: View {
    let deck: Deck
    let card: Flashcard?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var preferences: [UserPreferences]

    @State private var type: CardType = .reversible
    @State private var front = ""
    @State private var back = ""
    @State private var hint = ""
    @State private var notes = ""
    @State private var distractorsText = ""
    @State private var tagsText = ""
    @State private var isSuspended = false
    @State private var loaded = false

    private var isNew: Bool { card == nil }

    private var canSave: Bool {
        let f = front.trimmingCharacters(in: .whitespacesAndNewlines)
        if type == .cloze { return !ClozeParser.ordinals(in: f).isEmpty }
        return !f.isEmpty && !back.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section {
                Picker("Type", selection: $type) {
                    ForEach(CardType.allCases) { option in
                        Label(option.displayName, systemImage: option.systemImage).tag(option)
                    }
                }
            }

            Section(type == .cloze ? "Text with blanks" : "Front") {
                TextField(type == .cloze ? "The {{c1::answer}} is here" : "Question", text: $front, axis: .vertical)
                    .lineLimit(2...8)
                if type == .cloze {
                    Text("Wrap each blank as {{c1::answer}} or {{c1::answer::hint}}. Use c2, c3 for more blanks on the same card.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                TextField(type == .cloze ? "Summary of the sentence" : "Answer", text: $back, axis: .vertical)
                    .lineLimit(2...8)
            } header: {
                Text(type == .cloze ? "Summary (shown on the back)" : "Back")
            }

            Section("Optional") {
                TextField("Hint", text: $hint)
                TextField("Notes", text: $notes, axis: .vertical)
                    .lineLimit(1...5)
                TextField("Tags, comma separated", text: $tagsText)
            }

            if type == .multipleChoice {
                Section {
                    TextField("One wrong answer per line", text: $distractorsText, axis: .vertical)
                        .lineLimit(2...8)
                } header: {
                    Text("Wrong answers")
                } footer: {
                    Text("Extra wrong options. Leave empty to pick wrong answers from other cards in the deck.")
                }
            }

            if !isNew {
                Section {
                    Toggle("Suspend card", isOn: $isSuspended)
                } footer: {
                    Text("Suspended cards are not shown in study sessions.")
                }
            }
        }
        .navigationTitle(isNew ? "New Card" : "Edit Card")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save).disabled(!canSave)
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let card else { return }
        type = card.cardType
        front = card.front
        back = card.back
        hint = card.hint
        notes = card.notes
        distractorsText = card.customDistractors.joined(separator: "\n")
        tagsText = card.tags.joined(separator: ", ")
        isSuspended = card.isSuspended
    }

    private func save() {
        let tags = tagsText.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let distractors = distractorsText.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let startingEase = UserPreferences.canonical(among: preferences)?.startingEase ?? SchedulerSettings.default.startingEase

        let target: Flashcard
        if let card {
            target = card
            target.touch()
        } else {
            target = Flashcard(now: .now)
            context.insert(target)
            target.deck = deck
        }
        target.cardType = type
        target.front = front.trimmingCharacters(in: .whitespacesAndNewlines)
        target.back = back.trimmingCharacters(in: .whitespacesAndNewlines)
        target.hint = hint.trimmingCharacters(in: .whitespacesAndNewlines)
        target.notes = notes
        target.tags = tags
        target.customDistractors = type == .multipleChoice ? distractors : []
        target.isSuspended = isSuspended
        target.syncScheduleStates(in: context, startingEase: startingEase)
        deck.touch()
        try? context.save()
        dismiss()
    }
}
