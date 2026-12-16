//
//  NotesView.swift
//  Rasti
//
//  A journal of dated notes. Sort by date, by folder, or by month (journal).
//  Any note can be turned into a deck when its lines are "front :: back".
//

import SwiftUI

enum NoteSort: String, CaseIterable, Identifiable {
    case date = "Date"
    case folder = "Folder"
    case journal = "Journal"

    var id: String { rawValue }
}

struct NotesView: View {
    @State private var entries: [JournalEntry] = JournalStore.load()
    @State private var sort: NoteSort = .date
    @State private var editing: JournalEntry?
    @State private var creating = false
    @State private var message = ""
    @State private var shareURL: ExportedFile?
    @State private var importing = false

    private var sections: [(title: String, entries: [JournalEntry])] {
        switch sort {
        case .date:
            return [("Newest first", entries.sorted { $0.createdAt > $1.createdAt })]
        case .folder:
            let grouped = Dictionary(grouping: entries) { $0.folder.isEmpty ? "No folder" : $0.folder }
            return grouped.keys.sorted().map { key in
                (key, (grouped[key] ?? []).sorted { $0.createdAt > $1.createdAt })
            }
        case .journal:
            let formatter = DateFormatter()
            formatter.dateFormat = "LLLL yyyy"
            let grouped = Dictionary(grouping: entries) { formatter.string(from: $0.createdAt) }
            return grouped.keys
                .sorted { (grouped[$0]?.first?.createdAt ?? .distantPast) > (grouped[$1]?.first?.createdAt ?? .distantPast) }
                .map { key in (key, (grouped[key] ?? []).sorted { $0.createdAt > $1.createdAt }) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Sort by", selection: $sort) {
                        ForEach(NoteSort.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                if entries.isEmpty {
                    ContentUnavailableView(
                        "No Notes Yet",
                        systemImage: "note.text",
                        description: Text("Write a note to start your journal.")
                    )
                }

                ForEach(sections, id: \.title) { section in
                    Section(section.title) {
                        ForEach(section.entries) { entry in
                            Button { editing = entry } label: { NoteRow(entry: entry) }
                                .listRowBackground(entry.colorHex.isEmpty ? nil : Color(hex: entry.colorHex).opacity(0.25))
                                .swipeActions {
                                    Button("Delete", role: .destructive) { delete(entry) }
                                }
                        }
                    }
                }

                if !message.isEmpty {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .appPageBackground()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(NoteExport.Format.allCases) { format in
                            Button("Export as \(format.rawValue)") { exportNotes(format) }
                        }
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .disabled(entries.isEmpty)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { importing = true } label: {
                        Label("Import", systemImage: "square.and.arrow.down")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { creating = true } label: {
                        Label("New Note", systemImage: "square.and.pencil")
                    }
                }
            }
            .sheet(item: $shareURL) { url in
                ShareSheet(items: [url])
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: NoteImport.contentTypes, allowsMultipleSelection: true) { result in
                handleImport(result)
            }
            .sheet(isPresented: $creating) {
                NoteEditorView(entry: nil) { save($0) }
            }
            .sheet(item: $editing) { entry in
                NoteEditorView(entry: entry) { save($0) }
            }
        }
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
        VoiceNoteFiles.delete(entry.audioFileName)
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "Could not open the files: \(error.localizedDescription)"
        case .success(let urls):
            var added: [JournalEntry] = []
            var skipped: [String] = []
            for url in urls {
                // Files from the Files app need their access requested before reading.
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url) else {
                    skipped.append(url.lastPathComponent)
                    continue
                }
                let parsed = NoteImport.parse(data, filename: url.lastPathComponent)
                added += parsed.entries
                skipped += parsed.skipped
            }
            // Skip any note already present with the same title and creation time, so a
            // second import of the same files does not duplicate them.
            let fresh = added.filter { candidate in
                !entries.contains { $0.title == candidate.title && abs($0.createdAt.timeIntervalSince(candidate.createdAt)) < 1 }
            }
            entries.insert(contentsOf: fresh, at: 0)
            persist()
            let duplicates = added.count - fresh.count
            var summary = "Imported \(fresh.count) note\(fresh.count == 1 ? "" : "s")"
            if duplicates > 0 { summary += ", \(duplicates) already here" }
            if !skipped.isEmpty { summary += ". Could not read: \(skipped.joined(separator: ", "))" }
            message = summary
        }
    }

    private func exportNotes(_ format: NoteExport.Format) {
        do {
            shareURL = ExportedFile(url: try NoteExport.export(entries, as: format))
        } catch {
            message = "Could not export notes: \(error.localizedDescription)"
        }
    }

    private func persist() {
        do {
            try JournalStore.save(entries)
            message = ""
        } catch {
            message = "Could not save notes: \(error.localizedDescription)"
        }
    }
}

private struct NoteRow: View {
    let entry: JournalEntry

    private var titleText: String? {
        guard let title = entry.title, !title.isEmpty else { return nil }
        return title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let titleText {
                // Title first and larger, with the date small underneath it.
                Text(titleText)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(entry.fontColorHex.isEmpty ? Color.primary : Color(hex: entry.fontColorHex))
                    .lineLimit(2)
            }
            HStack {
                Text(entry.createdAt, format: .dateTime.day().month().year().hour().minute())
                    .font(.system(size: titleText == nil ? 12 : 10))
                    .foregroundStyle(.secondary)
                Spacer()
                if !entry.audioFileName.isEmpty {
                    Image(systemName: "mic.fill").font(.caption).foregroundStyle(.secondary)
                }
                if !entry.folder.isEmpty {
                    Label(entry.folder, systemImage: "folder")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            // The first lines of the note itself.
            Text(entry.text.components(separatedBy: .newlines).prefix(2).joined(separator: "\n"))
                .font(.system(size: min(entry.fontSize, 20), design: entry.fontDesign))
                .foregroundStyle(entry.fontColorHex.isEmpty ? Color.primary : Color(hex: entry.fontColorHex))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

extension JournalEntry {
    var fontDesign: Font.Design {
        switch fontStyle {
        case "serif": .serif
        case "mono": .monospaced
        default: .default
        }
    }
}

/// Wraps an exported file URL so it can drive a sheet.
struct ExportedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

/// The system share sheet, so the user picks where the file goes.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
