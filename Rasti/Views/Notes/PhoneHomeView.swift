//
//  PhoneHomeView.swift
//  Rasti
//
//  The iPhone home screen: four areas, Notebooks, Decks, Summary and Settings.
//  Notebooks pushes onto this screen. Decks, Summary, Settings and the note editor
//  open as sheets, because each already has its own navigation stack; nesting one
//  stack inside another crashed or broke navigation. iPad keeps the sidebar layout in
//  NotesWorkspaceView. Rows are 44pt or taller and text follows Dynamic Type.
//

import SwiftUI
import UIKit

/// Pushed destinations on the iPhone stack. Only notebook screens are pushed.
enum PhoneRoute: Hashable {
    case notebooks
    case notes(NoteScope)
}

struct PhoneHomeView: View {
    @State private var showDecks = false
    @State private var showSummary = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink(value: PhoneRoute.notebooks) {
                        rowLabel("Notebooks", "books.vertical")
                    }
                    Button { showDecks = true } label: {
                        rowLabel("Decks", "rectangle.stack", chevron: true)
                    }
                    Button { showSummary = true } label: {
                        rowLabel("Summary", "chart.bar.xaxis", chevron: true)
                    }
                    Button { showSettings = true } label: {
                        rowLabel("Settings", "gearshape", chevron: true)
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Rasti")
            .appPageBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // The cloud opens Settings, where the GitHub backup is.
                    Button { showSettings = true } label: {
                        Image(systemName: "icloud")
                    }
                    .accessibilityLabel("Backup settings")
                }
            }
            .navigationDestination(for: PhoneRoute.self) { route in
                switch route {
                case .notebooks: NotebookListView()
                case .notes(let scope): NotesListView(scope: scope)
                }
            }
        }
        .sheet(isPresented: $showDecks) { DeckListView() }
        .sheet(isPresented: $showSummary) { SummaryView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private func rowLabel(_ title: String, _ symbol: String, chevron: Bool = false) -> some View {
        HStack {
            Label(title, systemImage: symbol)
                .font(.body)
                .foregroundStyle(.primary)
            if chevron {
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(minHeight: 44, alignment: .leading)
        .contentShape(.rect)
    }
}

/// Notebooks: All Notes, each folder, and notes with no folder.
struct NotebookListView: View {
    var body: some View {
        let entries = JournalStore.load()
        let folders = Array(Set(entries.map(\.folder).filter { !$0.isEmpty })).sorted()
        List {
            NavigationLink(value: PhoneRoute.notes(.all)) {
                Label("All Notes", systemImage: "tray.full")
                    .frame(minHeight: 44, alignment: .leading)
            }
            ForEach(folders, id: \.self) { name in
                NavigationLink(value: PhoneRoute.notes(.folder(name))) {
                    Label(name, systemImage: "folder")
                        .frame(minHeight: 44, alignment: .leading)
                }
            }
            if entries.contains(where: { $0.folder.isEmpty }) {
                NavigationLink(value: PhoneRoute.notes(.unfiled)) {
                    Label("No folder", systemImage: "tray")
                        .frame(minHeight: 44, alignment: .leading)
                }
            }
        }
        .navigationTitle("Notebooks")
        .appPageBackground()
    }
}

/// The notes in one notebook, with search, New Note, and export from a long-press.
struct NotesListView: View {
    let scope: NoteScope

    @State private var entries: [JournalEntry] = []
    @State private var query = ""
    @State private var newEntry: JournalEntry?
    @State private var editing: JournalEntry?
    @State private var shareURL: ExportedFile?
    @State private var message = ""
    @State private var importing = false

    private var title: String {
        switch scope {
        case .all: "All Notes"
        case .folder(let name): name
        case .unfiled: "No folder"
        }
    }

    private var visible: [JournalEntry] {
        var list = entries
        switch scope {
        case .all: break
        case .folder(let name): list = list.filter { $0.folder == name }
        case .unfiled: list = list.filter { $0.folder.isEmpty }
        }
        let term = query.trimmingCharacters(in: .whitespaces)
        if !term.isEmpty {
            list = list.filter {
                ($0.title ?? "").localizedCaseInsensitiveContains(term) || $0.text.localizedCaseInsensitiveContains(term)
            }
        }
        return list.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        List {
            ForEach(visible) { entry in
                Button { editing = entry } label: {
                    PhoneNoteRow(entry: entry)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button { export(entry, .markdown) } label: {
                        Label("Export as Markdown", systemImage: "doc.plaintext")
                    }
                    Button { export(entry, .pdf) } label: {
                        Label("Export as PDF", systemImage: "doc.richtext")
                    }
                    Button { UIPasteboard.general.string = entry.text } label: {
                        Label("Copy text", systemImage: "doc.on.doc")
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { delete(entry) }
                }
            }
            if !message.isEmpty {
                Text(message).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .searchable(text: $query, prompt: "Search notes")
        .navigationTitle(title)
        .appPageBackground()
        .overlay {
            if visible.isEmpty {
                ContentUnavailableView("No Notes", systemImage: "note.text")
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { importing = true } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { newNote() } label: {
                    Label("New Note", systemImage: "square.and.pencil")
                }
            }
        }
        .sheet(item: $editing) { entry in
            NoteEditorView(entry: entry) { save($0) }
        }
        .sheet(item: $newEntry) { entry in
            NoteEditorView(entry: entry) { save($0) }
        }
        .sheet(item: $shareURL) { file in
            ShareSheet(items: [file.url])
        }
        .onAppear { entries = JournalStore.load() }
        .fileImporter(isPresented: $importing, allowedContentTypes: NoteImport.contentTypes, allowsMultipleSelection: true) { result in
            handleImport(result)
        }
    }

    private func newNote() {
        let now = Date()
        let folder: String
        if case .folder(let name) = scope { folder = name } else { folder = "" }
        newEntry = JournalEntry(id: UUID(), createdAt: now, updatedAt: now, text: "", folder: folder)
    }

    private func save(_ entry: JournalEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else {
            entries.insert(entry, at: 0)
        }
        persist()
    }

    private func delete(_ entry: JournalEntry) {
        entries.removeAll { $0.id == entry.id }
        if persist() { VoiceNoteFiles.delete(entry.audioFileName) }
    }

    private func export(_ entry: JournalEntry, _ format: NoteExport.Format) {
        do {
            shareURL = ExportedFile(url: try NoteExport.export([entry], as: format))
        } catch {
            message = "Could not export: \(error.localizedDescription)"
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "Could not open the files: \(error.localizedDescription)"
        case .success(let urls):
            let result = NoteImport.notesToAdd(from: urls, existing: entries)
            entries.insert(contentsOf: result.fresh, at: 0)
            persist()
            message = result.summary
        }
    }

    @discardableResult
    private func persist() -> Bool {
        do {
            try JournalStore.save(entries)
            message = ""
            return true
        } catch {
            message = "Could not save notes: \(error.localizedDescription)"
            return false
        }
    }
}

/// One note in a list: title, date, and the first two lines.
private struct PhoneNoteRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.title?.isEmpty == false ? entry.title ?? "" : "Untitled")
                .font(.headline)
            Text(entry.createdAt, format: .dateTime.day().month().year().hour().minute())
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(entry.text.components(separatedBy: .newlines).prefix(2).joined(separator: "\n"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }
}
