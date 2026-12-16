//
//  NotesWorkspaceView.swift
//  Rasti
//
//  The notes screen in the OneNote-style layout. A title bar runs across the top,
//  with a tab row (Home, Insert, Draw, View) under it. Below that, a sidebar holds
//  the notebooks (each folder is a notebook) and Decks, Summary and Settings.
//  The middle column lists notes, and the right column holds the open note.
//  Working now: notes from your existing journal, search, Date & Time, sidebar
//  toggle, export as Markdown or PDF, copy text, and the share sheet (AirDrop
//  included). Formatting, drawing and the other Insert items are not built yet.
//

import SwiftUI

enum NoteScope: Hashable {
    case all
    case folder(String)
    case unfiled
}

enum WorkspaceArea: Hashable {
    case notes, decks, summary, settings
}

struct NotesWorkspaceView: View {
    @State private var entries: [JournalEntry] = JournalStore.load()
    @State private var area: WorkspaceArea = .notes
    @State private var scope: NoteScope = .all
    @State private var selectedID: UUID?
    @State private var query = ""
    @State private var ribbonTab = "Home"
    @State private var sidebarShown = true
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var shareURL: ExportedFile?
    @State private var message = ""
    /// Changing this reloads the open note's editor, so an Insert shows at once.
    @State private var editorRevision = 0
    /// The open note's unsaved text, kept so Export, Copy and switching notes never lose it.
    @State private var draft: JournalEntry?
    @State private var stampToken = 0
    @State private var importing = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var folders: [String] {
        Array(Set(entries.map(\.folder).filter { !$0.isEmpty })).sorted()
    }

    private var selected: JournalEntry? {
        entries.first { $0.id == selectedID }
    }

    /// True only when a notebook is chosen (a folder, or No folder). All Notes and the
    /// Decks, Summary and Settings screens are not notebooks, so the tab row and Share hide.
    private var inNotebook: Bool {
        area == .notes && scope != .all
    }

    /// The notes in the chosen notebook, filtered by the search box, newest first.
    private var visibleEntries: [JournalEntry] {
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

    private var scopeName: String {
        switch scope {
        case .all: "All Notes"
        case .folder(let name): name
        case .unfiled: "No folder"
        }
    }

    /// Hiding the sidebar leaves the note list and the note on screen.
    /// The split view's column state. Revealing the sidebar on a page other than notes shows only the main sidebar, not the note list.
    private var visibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { columns },
            set: { newValue in
                columns = (area != .notes && newValue == .all) ? .doubleColumn : newValue
            })
    }

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            // The tab row edits notes, so it shows only when a notebook is open.
            if inNotebook { ribbon }
            NavigationSplitView(columnVisibility: visibility) {
                sidebar
                    .navigationSplitViewColumnWidth(min: 170, ideal: 200, max: 240)
            } content: {
                pageList
                    .navigationSplitViewColumnWidth(min: 140, ideal: 160, max: 190)
            } detail: {
                detail
            }
        }
        .appPageBackground()
        .onChange(of: selectedID) { previous, _ in flushDraft(previous) }
        .onChange(of: area) { _, newArea in
            columns = newArea == .notes ? (sidebarShown ? .all : .doubleColumn) : .detailOnly
        }
        .onChange(of: sidebarShown) { _, shown in
            if area == .notes { columns = shown ? .all : .doubleColumn }
        }
        .onAppear { entries = JournalStore.load() }
        .fileImporter(isPresented: $importing, allowedContentTypes: NoteImport.contentTypes, allowsMultipleSelection: true) { result in
            handleImport(result)
        }
        .sheet(item: $shareURL) { file in
            ShareSheet(items: [file.url])
        }
    }

    // MARK: - Title bar

    /// On iPhone (compact width) the window dots and Undo/Redo move out of the way, and
    /// Open, Back and Forward go into the "..." menu, so the bar fits. iPad shows the full row.
    /// The title is centred over the whole bar, so it stays in the middle either way.
    private var titleBar: some View {
        let compact = sizeClass == .compact
        return ZStack {
            Text("Rasti")
                .font(.subheadline.weight(.semibold))
            HStack(spacing: compact ? 10 : 14) {
                if !compact {
                    HStack(spacing: 8) {
                        Circle().fill(Color(hex: "#FF5F57")).frame(width: 12, height: 12)
                        Circle().fill(Color(hex: "#FEBC2E")).frame(width: 12, height: 12)
                        Circle().fill(Color(hex: "#28C840")).frame(width: 12, height: 12)
                    }
                    Group {
                        Image(systemName: "arrow.uturn.backward")
                        Image(systemName: "arrow.uturn.forward")
                        Image(systemName: "folder")
                        Image(systemName: "arrow.left.circle")
                        Image(systemName: "arrow.right.circle")
                    }
                    .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
                // The cloud opens Settings, where the GitHub backup is.
                Button { area = .settings } label: {
                    Image(systemName: "icloud")
                }
                .buttonStyle(.plain)
                // Open, Back, Forward and Share act on notes, so they show only for notes.
                if inNotebook {
                Menu {
                    // Placeholders until navigation history exists.
                    Button("Open") { }.disabled(true)
                    Button("Back") { }.disabled(true)
                    Button("Forward") { }.disabled(true)
                } label: {
                    Image(systemName: compact ? "ellipsis.circle" : "ellipsis")
                }
                Menu {
                    Button("Export as Markdown") { export(.markdown) }
                    Button("Export as PDF") { export(.pdf) }
                    Button("Copy text") { copyText() }
                } label: {
                    if compact {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(7)
                            .background(Color(hex: "#5B2FB8"), in: .circle)
                    } else {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color(hex: "#5B2FB8"), in: .capsule)
                    }
                }
                .disabled(selected == nil)
                }
            }
            .font(.body)
            .foregroundStyle(.primary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.bar)
    }

    // MARK: - Ribbon: Home, Insert, Draw, View

    private var ribbon: some View {
        VStack(spacing: 0) {
            HStack(spacing: sizeClass == .compact ? 18 : 28) {
                ForEach(["Home", "Insert", "Draw", "View"], id: \.self) { tab in
                    Button { ribbonTab = tab } label: {
                        VStack(spacing: 4) {
                            Text(tab)
                                .font(.subheadline.weight(ribbonTab == tab ? .bold : .regular))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .fixedSize()
                            Capsule()
                                .fill(ribbonTab == tab ? Color(hex: "#5B2FB8") : .clear)
                                .frame(height: 3)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 2)
            .background(.bar)
            .overlay(alignment: .bottom) {
                Rectangle().fill(.primary.opacity(0.12)).frame(height: 1)
            }
            Group {
                switch ribbonTab {
                case "Insert": insertRow
                case "Draw": drawRow
                case "View": viewRow
                default: homeRow
                }
            }
            .background(.bar)
        }
    }

    /// Home: formatting is not in notes yet, so the buttons are shown but off.
    private var homeRow: some View {
        HStack(spacing: 4) {
            ForEach(["bold", "italic", "underline", "strikethrough"], id: \.self) { symbol in
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 40, height: 34)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Text("Formatting comes later").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    /// Insert: Date & Time works; the rest are shown but off until they are built.
    private var insertRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                insertButton("doc", "File", enabled: false)
                insertButton("printer", "Printout", enabled: false)
                insertButton("photo", "Pictures", enabled: false)
                insertButton("camera.viewfinder", "Screen Clipping", enabled: false)
                insertButton("waveform", "Audio Recording", enabled: false)
                insertButton("person.2", "Meeting Details", enabled: false)
                Button { insertDateTime() } label: {
                    Label("Date & Time", systemImage: "calendar")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.background.opacity(0.6), in: .rect(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(selected == nil)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private func insertButton(_ symbol: String, _ title: String, enabled: Bool) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.background.opacity(0.6), in: .rect(cornerRadius: 8))
            .foregroundStyle(enabled ? .primary : .tertiary)
            .lineLimit(1)
            .fixedSize()
    }

    /// Draw: not built yet, so it is shown as a note.
    private var drawRow: some View {
        Text("Drawing comes later")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
    }

    /// View: show or hide the sidebar.
    private var viewRow: some View {
        Toggle("Show sidebar", isOn: $sidebarShown)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
    }

    // MARK: - Left sidebar: notebooks, then Decks, Summary and Settings

    private var sidebar: some View {
        List {
            Section("Notebooks") {
                scopeRow(.all, "All Notes", "tray.full")
                ForEach(folders, id: \.self) { name in
                    scopeRow(.folder(name), name, "folder")
                }
                if entries.contains(where: { $0.folder.isEmpty }) {
                    scopeRow(.unfiled, "No folder", "tray")
                }
            }
            Section {
                areaRow(.decks, "Decks", "rectangle.stack")
                areaRow(.summary, "Summary", "chart.bar.xaxis")
                areaRow(.settings, "Settings", "gearshape")
            }
        }
        // No big "Notebooks" heading here: the notebook's name shows in the middle column.
        .toolbar(.hidden, for: .navigationBar)
        .appPageBackground()
    }

    private func scopeRow(_ value: NoteScope, _ title: String, _ symbol: String) -> some View {
        Button {
            area = .notes
            scope = value
            selectedID = nil
        } label: {
            Label(title, systemImage: symbol)
        }
        .listRowBackground(scope == value && area == .notes ? Color.accentColor.opacity(0.15) : nil)
    }

    private func areaRow(_ target: WorkspaceArea, _ title: String, _ symbol: String) -> some View {
        Button { area = target } label: { Label(title, systemImage: symbol) }
            .listRowBackground(area == target ? Color.accentColor.opacity(0.15) : nil)
    }

    // MARK: - Middle: the notes in the chosen notebook

    private var pageList: some View {
        Group {
            if area == .notes {
                List(selection: $selectedID) {
                    ForEach(visibleEntries) { entry in
                        NoteListRow(entry: entry)
                            .tag(entry.id)
                            .swipeActions {
                                Button("Delete", role: .destructive) { delete(entry) }
                            }
                    }
                }
                .searchable(text: $query, prompt: "Search notes")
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
            } else {
                ContentUnavailableView("Rasti", systemImage: "square.grid.2x2")
            }
        }
        .navigationTitle(area == .notes ? scopeName : "")
        .navigationBarTitleDisplayMode(.inline)
        .appPageBackground()
    }

    // MARK: - Right: the open note, or Decks, Summary and Settings

    @ViewBuilder
    private var detail: some View {
        switch area {
        case .notes:
            VStack(spacing: 0) {
                if !message.isEmpty {
                    Text(message).font(.footnote).foregroundStyle(.secondary).padding(8)
                }
                if let entry = selected {
                    NoteEditorView(
                        entry: entry,
                        stampToken: stampToken,
                        onCancel: { draft = nil; editorRevision += 1 },
                        onDraft: { draft = $0 }
                    ) { save($0) }
                        .id("\(entry.id.uuidString)-\(editorRevision)")
                } else {
                    ContentUnavailableView("No Note Selected", systemImage: "note.text")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            // Same lavender page as an open note, so the panel does not flash white.
            .appPageBackground()
        case .decks:
            NavigationStack { DeckListView() }
        case .summary:
            NavigationStack { SummaryView() }
        case .settings:
            NavigationStack { SettingsView() }
        }
    }

    // MARK: - Actions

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

    private func newNote() {
        let now = Date()
        let entry = JournalEntry(id: UUID(), createdAt: now, updatedAt: now, text: "",
                                 folder: { if case .folder(let name) = scope { return name } else { return "" } }())
        entries.insert(entry, at: 0)
        area = .notes
        selectedID = entry.id
        persist()
    }

    private func save(_ entry: JournalEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else {
            entries.insert(entry, at: 0)
        }
        if draft?.id == entry.id { draft = nil }
        persist()
    }

    /// Saves the open note's unsaved text when another note is opened.
    private func flushDraft(_ previous: UUID?) {
        guard let pending = draft, pending.id == previous else { draft = nil; return }
        draft = nil
        guard let saved = entries.first(where: { $0.id == previous }) else { return }
        let changed = pending.text != saved.text || pending.title != saved.title
            || pending.folder != saved.folder || pending.colorHex != saved.colorHex
            || pending.fontSize != saved.fontSize || pending.fontColorHex != saved.fontColorHex
            || pending.fontStyle != saved.fontStyle || pending.audioFileName != saved.audioFileName
        if changed {
            var entry = pending
            entry.updatedAt = Date.now
            save(entry)
        }
    }

    /// The note on screen: its unsaved draft when there is one, otherwise the saved note.
    private var currentNote: JournalEntry? {
        if let draft, draft.id == selectedID { return draft }
        return selected
    }

    private func delete(_ entry: JournalEntry) {
        entries.removeAll { $0.id == entry.id }
        if selectedID == entry.id { selectedID = nil }
        if draft?.id == entry.id { draft = nil }
        // The recording is removed only after the save succeeds, so a failed save never leaves a note without its audio.
        if persist() { VoiceNoteFiles.delete(entry.audioFileName) }
    }

    /// Adds the current date and time to the end of the open note, in the editor, so unsaved text stays.
    private func insertDateTime() {
        guard selectedID != nil else { return }
        stampToken += 1
    }

    private func export(_ format: NoteExport.Format) {
        guard let entry = currentNote else { return }
        do {
            shareURL = ExportedFile(url: try NoteExport.export([entry], as: format))
        } catch {
            message = "Could not export: \(error.localizedDescription)"
        }
    }

    private func copyText() {
        guard let entry = currentNote else { return }
        UIPasteboard.general.string = entry.text
        message = "Copied the note's text"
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

/// One row in the note list: title, date, and the first two lines.
private struct NoteListRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.title?.isEmpty == false ? entry.title ?? "" : "Untitled")
                .font(.subheadline.weight(.semibold))
            Text(entry.createdAt, format: .dateTime.day().month().year().hour().minute())
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(entry.text.components(separatedBy: .newlines).prefix(2).joined(separator: "\n"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}
