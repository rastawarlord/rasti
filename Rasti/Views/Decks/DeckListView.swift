//
//  DeckListView.swift
//  Rasti
//
//  Deck library: search, create, edit, delete, import and export.
//

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct DeckListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Deck.sortOrder) private var allDecks: [Deck]

    @State private var search = ""
    @State private var creating = false
    @State private var editing: Deck?
    @State private var importing = false
    @State private var importingAnki = false
    @State private var pastingQuizlet = false
    @State private var showingImportGuide = false
    @State private var exportFile: ExportFile?
    @State private var deckToDelete: Deck?
    @State private var message: String?
    @AppStorage("decksLayout") private var layoutMode = "board"
    @State private var arranging = false

    private var decks: [Deck] {
        let active = allDecks.filter { !$0.isArchived }
        guard !search.isEmpty else { return active }
        return active.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if decks.isEmpty {
                    ContentUnavailableView {
                        Label("No Decks Yet", systemImage: "rectangle.stack")
                    } description: {
                        Text("Create a deck, or import a Rasti deck file.")
                    } actions: {
                        Button("New Deck") { creating = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else if layoutMode == "board" {
                    DeckBoardView(decks: decks, arranging: $arranging)
                } else {
                    List {
                        ForEach(decks) { deck in
                            NavigationLink(value: deck) {
                                DeckRow(deck: deck)
                            }
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { editing = deck }
                                Button("Delete", systemImage: "trash", role: .destructive) { deckToDelete = deck }
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Delete", role: .destructive) { deckToDelete = deck }
                                Button("Edit") { editing = deck }
                                    .tint(.indigo)
                            }
                        }
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .appPageBackground()
            .navigationDestination(for: Deck.self) { DeckDetailView(deck: $0) }
            .searchable(text: $search, prompt: "Search decks")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        layoutMode = layoutMode == "board" ? "list" : "board"
                        arranging = false
                    } label: {
                        Label(layoutMode == "board" ? "List view" : "Board view",
                              systemImage: layoutMode == "board" ? "list.bullet" : "square.grid.2x2")
                    }
                }
                if layoutMode == "board" {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            arranging.toggle()
                        } label: {
                            Label(arranging ? "Done arranging" : "Arrange",
                                  systemImage: arranging ? "checkmark" : "arrow.up.left.and.arrow.down.right")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("New Deck", systemImage: "plus") { creating = true }
                }
                // primaryAction, not secondaryAction: on iPad a secondary item is folded into the
                // system "..." overflow, which then shows "More" as a submenu, so the import items
                // took two taps to reach.
                ToolbarItem(placement: .primaryAction) {
                    Menu("More", systemImage: "ellipsis.circle") {
                        Button("Import Deck File", systemImage: "square.and.arrow.down") { importing = true }
                        Button("Import from Quizlet", systemImage: "doc.on.clipboard") { pastingQuizlet = true }
                        Button("Import Anki or Tab File", systemImage: "doc.text") { importingAnki = true }
                        Button("Import Steps by App", systemImage: "questionmark.circle") { showingImportGuide = true }
                        Divider()
                        Button("Add Starter Deck", systemImage: "sparkles", action: addStarterDeck)
                        Button("Export All Decks", systemImage: "square.and.arrow.up", action: exportAll)
                            .disabled(allDecks.isEmpty)
                    }
                }
            }
            .sheet(isPresented: $creating) {
                DeckEditorView(deck: nil)
            }
            .sheet(isPresented: $pastingQuizlet) {
                QuizletImportView()
            }
            .sheet(isPresented: $showingImportGuide) {
                NavigationStack { ImportGuideView() }
            }
            .sheet(item: $editing) { deck in
                DeckEditorView(deck: deck)
            }
            .sheet(item: $exportFile) { file in
                ExportSheet(file: file)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .fileImporter(isPresented: $importingAnki, allowedContentTypes: [.plainText]) { result in
                importAnki(result)
            }
            .confirmationDialog(
                "Delete this deck?",
                isPresented: Binding(get: { deckToDelete != nil }, set: { if !$0 { deckToDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete Deck and Its Cards", role: .destructive) {
                    if let deck = deckToDelete { context.delete(deck); try? context.save() }
                    deckToDelete = nil
                }
            } message: {
                Text("All cards and their review history in this deck are deleted. This cannot be undone.")
            }
            .alert("Import", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") { message = nil }
            } message: {
                Text(message ?? "")
            }
        }
    }

    /// Imports the bundled Claude Code slash-command deck, once.
    private func addStarterDeck() {
        if allDecks.contains(where: { $0.name == "Claude Code Slash Commands" }) {
            message = "The starter deck is already in your library."
            return
        }
        guard let url = Bundle.main.url(forResource: "claude-code-slash-commands", withExtension: "json") else {
            message = "The starter deck file is missing from the app."
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let report = try DeckExchange.importDecks(from: data, into: context)
            message = "Added the starter deck with \(report.cardsCreated) cards."
        } catch {
            message = "The starter deck could not be added: \(error.localizedDescription)"
        }
    }

    private func exportAll() {
        do {
            let data = try DeckExchange.export(decks: allDecks.filter { !$0.isArchived })
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("rasti-decks.json")
            try data.write(to: url, options: .atomic)
            exportFile = ExportFile(url: url)
        } catch {
            message = "Export failed: \(error.localizedDescription)"
        }
    }

    /// Makes one deck from an Anki "Notes in Plain Text" file or a tab-separated file.
    private func importAnki(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            message = "Could not open the file: \(error.localizedDescription)"
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                message = "Could not read \(url.lastPathComponent)."
                return
            }
            let pairs = AnkiImport.pairs(from: text)
            guard !pairs.isEmpty else {
                message = "No cards found in \(url.lastPathComponent). Use Anki's Notes in Plain Text export, or a file with a tab between front and back."
                return
            }
            do {
                let count = try QuizletImport.importDeck(named: url.deletingPathExtension().lastPathComponent,
                                                         pairs: pairs, into: context)
                message = "Added \(count) cards to a new deck."
            } catch {
                message = "Import failed: \(error.localizedDescription)"
            }
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            message = "Import failed: \(error.localizedDescription)"
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let report = try DeckExchange.importDecks(from: data, into: context)
                message = "Created \(report.decksCreated) deck(s) and \(report.cardsCreated) card(s)."
                    + (report.cardsSkipped > 0 ? " Skipped \(report.cardsSkipped) unusable card(s)." : "")
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ExportSheet: View {
    let file: ExportFile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "square.and.arrow.up.on.square")
                    .font(.system(size: 44))
                    .foregroundStyle(.tint)
                Text("Your decks are ready to share as a JSON file.")
                    .multilineTextAlignment(.center)
                ShareLink(item: file.url) {
                    Label("Share File", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct DeckRow: View {
    let deck: Deck
    var now: Date = .now

    var body: some View {
        let counts = DeckStats.counts(for: deck, now: now)
        HStack(spacing: 12) {
            Circle()
                .fill(Color(hex: deck.theme.accentHex))
                .frame(width: 12, height: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(deck.name).font(.headline)
                if !deck.deckDescription.isEmpty {
                    Text(deck.deckDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            HStack(spacing: 6) {
                CountBadge(value: counts.new, label: "New", color: .blue)
                CountBadge(value: counts.learning, label: "Learning", color: .orange)
                CountBadge(value: counts.due, label: "Due", color: .green)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct CountBadge: View {
    let value: Int
    let label: String
    let color: Color

    var body: some View {
        Text("\(value)")
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(value > 0 ? color : .secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background((value > 0 ? color : .gray).opacity(0.15), in: Capsule())
            .accessibilityLabel("\(value) \(label)")
    }
}
