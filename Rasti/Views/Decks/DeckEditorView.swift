//
//  DeckEditorView.swift
//  Rasti
//
//  Create or edit a deck's name, description and colour theme.
//

import SwiftData
import SwiftUI

struct DeckEditorView: View {
    let deck: Deck?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var summary = ""
    @State private var theme = DeckTheme.default

    private var isNew: Bool { deck == nil }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Deck") {
                    TextField("Name", text: $name)
                    TextField("Description (optional)", text: $summary, axis: .vertical)
                        .lineLimit(1...3)
                }

                Section("Colour theme") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(DeckTheme.presets, id: \.self) { preset in
                                Button {
                                    theme = preset
                                } label: {
                                    Circle()
                                        .fill(Color(hex: preset.accentHex))
                                        .frame(width: 36, height: 36)
                                        .overlay {
                                            if preset == theme {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Theme \(preset.accentHex)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    Picker("Surface", selection: $theme.surfaceStyle) {
                        ForEach(DeckSurfaceStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "New Deck" : "Edit Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
            }
            .onAppear {
                if let deck {
                    name = deck.name
                    summary = deck.deckDescription
                    theme = deck.theme
                }
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let deck {
            deck.name = trimmed
            deck.deckDescription = summary
            deck.theme = theme
            deck.touch()
        } else {
            let count = (try? context.fetchCount(FetchDescriptor<Deck>())) ?? 0
            let created = Deck(name: trimmed, deckDescription: summary, theme: theme, sortOrder: count)
            context.insert(created)
        }
        try? context.save()
        dismiss()
    }
}
