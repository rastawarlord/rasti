//
//  QuizletImportView.swift
//  Rasti
//
//  Paste a set exported from Quizlet, check the count, and make a deck from it.
//

import SwiftData
import SwiftUI

struct QuizletImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var deckName = "Quizlet deck"
    @State private var pasted = ""
    @State private var rowSeparator = ""
    @State private var status = ""

    private var pairs: [QuizletImport.Pair] {
        QuizletImport.parse(pasted, rowSeparator: rowSeparator)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Deck name") {
                    TextField("Deck name", text: $deckName)
                }
                Section {
                    TextEditor(text: $pasted)
                        .frame(minHeight: 200)
                        .font(.system(.body, design: .monospaced))
                        .autocorrectionDisabled()
                } header: {
                    Text("Pasted set")
                } footer: {
                    Text("In Quizlet, open the set, choose Export, keep the default separators (tab, then new line), and copy the text. Paste it here.")
                }
                Section {
                    TextField("Only if you changed the row separator", text: $rowSeparator)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Leave this empty for the default new-line separator.")
                }
                Section {
                    Text("\(pairs.count) cards found").foregroundStyle(.secondary)
                    if !status.isEmpty {
                        Text(status).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Import from Quizlet")
            .navigationBarTitleDisplayMode(.inline)
            .appPageBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") { runImport() }
                        .disabled(pairs.isEmpty)
                }
            }
        }
    }

    private func runImport() {
        do {
            let count = try QuizletImport.importDeck(named: deckName, pairs: pairs, into: context)
            status = "Added \(count) cards."
            dismiss()
        } catch {
            status = "Could not import: \(error.localizedDescription)"
        }
    }
}
