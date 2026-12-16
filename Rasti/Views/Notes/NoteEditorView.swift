//
//  NoteEditorView.swift
//  Rasti
//
//  Writes one note: text, folder, card colour, font size, font colour and
//  font style. "Make deck" turns its "front :: back" lines into a new deck.
//

import SwiftData
import SwiftUI

struct NoteEditorView: View {
    let original: JournalEntry?
    let onSave: (JournalEntry) -> Void
    /// Bumped by the Insert menu to add the date and time at the end, without losing unsaved text.
    let stampToken: Int
    /// iPad only: throws away unsaved edits and shows the saved note again.
    let onCancel: (() -> Void)?
    /// Reports the unsaved draft, so Export and Copy can use what is on screen.
    let onDraft: ((JournalEntry) -> Void)?

    private static let tints = ["", "#D97757", "#FFD60A", "#30D158", "#0A84FF", "#BF5AF2", "#FF453A"]
    private static let inkColors = ["", "#FFFFFF", "#000000", "#D97757", "#0A84FF", "#30D158", "#FF453A"]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var title: String
    @State private var text: String
    @State private var folder: String
    @State private var colorHex: String
    @State private var fontSize: Double
    @State private var fontColorHex: String
    @State private var fontStyle: String
    @State private var audioFileName: String
    @State private var entryID: UUID
    @State private var created: Date
    @State private var recorder = VoiceRecorder()
    @State private var player = VoicePlayer()
    @State private var status = ""

    init(entry: JournalEntry?, stampToken: Int = 0, onCancel: (() -> Void)? = nil,
         onDraft: ((JournalEntry) -> Void)? = nil, onSave: @escaping (JournalEntry) -> Void) {
        self.original = entry
        self.onSave = onSave
        self.stampToken = stampToken
        self.onCancel = onCancel
        self.onDraft = onDraft
        _created = State(initialValue: entry?.createdAt ?? Date.now)
        _title = State(initialValue: entry?.title ?? "")
        _text = State(initialValue: entry?.text ?? "")
        _folder = State(initialValue: entry?.folder ?? "")
        _colorHex = State(initialValue: entry?.colorHex ?? "")
        _fontSize = State(initialValue: entry?.fontSize ?? 17)
        _fontColorHex = State(initialValue: entry?.fontColorHex ?? "")
        _fontStyle = State(initialValue: entry?.fontStyle ?? "default")
        _audioFileName = State(initialValue: entry?.audioFileName ?? "")
        _entryID = State(initialValue: entry?.id ?? UUID())
    }

    /// The note as it is on screen now, saved or not. Its dates stay fixed, so comparing drafts is stable.
    private var draftEntry: JournalEntry {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return JournalEntry(
            id: entryID, createdAt: created, updatedAt: created, text: text,
            title: trimmedTitle.isEmpty ? nil : trimmedTitle,
            folder: folder.trimmingCharacters(in: .whitespacesAndNewlines),
            colorHex: colorHex, fontSize: fontSize, fontColorHex: fontColorHex,
            fontStyle: fontStyle, audioFileName: audioFileName)
    }

    private var isBlank: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var fontDesign: Font.Design {
        switch fontStyle {
        case "serif": .serif
        case "mono": .monospaced
        default: .default
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Title (optional)", text: $title)
                }

                Section {
                    TextEditor(text: $text)
                        .font(.system(size: fontSize, design: fontDesign))
                        .foregroundStyle(fontColorHex.isEmpty ? Color.primary : Color(hex: fontColorHex))
                        .frame(minHeight: 260)
                } footer: {
                    Text("Write freely. A line written as \"front :: back\" can become a flashcard.")
                }

                Section("Folder") {
                    TextField("Folder name (optional)", text: $folder)
                        .autocorrectionDisabled()
                }

                Section("Card colour") {
                    swatchRow(Self.tints, selected: colorHex) { colorHex = $0 }
                }

                Section("Text") {
                    Stepper("Font size: \(Int(fontSize))", value: $fontSize, in: 12...32)
                    Picker("Font style", selection: $fontStyle) {
                        Text("Default").tag("default")
                        Text("Serif").tag("serif")
                        Text("Mono").tag("mono")
                    }
                    .pickerStyle(.segmented)
                    swatchRow(Self.inkColors, selected: fontColorHex) { fontColorHex = $0 }
                }

                Section {
                    if recorder.isRecording {
                        Button("Stop recording", role: .destructive) { stopRecording() }
                    } else {
                        Button { startRecording() } label: {
                            Label("Record voice note", systemImage: "mic")
                        }
                    }
                    if !audioFileName.isEmpty && !recorder.isRecording {
                        Button { playVoiceNote() } label: {
                            Label("Play voice note", systemImage: "play.circle")
                        }
                        Button { transcribeVoiceNote() } label: {
                            Label("Turn voice note into text", systemImage: "text.bubble")
                        }
                        Button("Delete voice note", role: .destructive) { deleteVoiceNote() }
                    }
                } header: {
                    Text("Voice note")
                } footer: {
                    Text("Recording and transcription start only when you tap them. The first time, iPhone asks for microphone and speech recognition access. Transcription uses on-device recognition when your device supports it.")
                }

                Section {
                    Button("Make deck from these lines") { makeDeck() }
                        .disabled(JournalStore.cardPairs(from: text).isEmpty)
                    if !status.isEmpty {
                        Text(status).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(original == nil ? "New Note" : "Note")
            .appPageBackground()
            .onChange(of: stampToken) { _, _ in appendStamp() }
            .onChange(of: draftEntry) { _, newValue in onDraft?(newValue) }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel?(); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(isBlank)
                }
            }
        }
    }

    /// Row of colour circles. An empty value means "none" (shown as a grey ring).
    private func swatchRow(_ values: [String], selected: String, pick: @escaping (String) -> Void) -> some View {
        HStack(spacing: 12) {
            ForEach(values, id: \.self) { value in
                Button { pick(value) } label: {
                    Circle()
                        .fill(value.isEmpty ? Color.gray.opacity(0.25) : Color(hex: value))
                        .frame(width: 30, height: 30)
                        .overlay(Circle().stroke(Color.primary, lineWidth: value == selected ? 3 : 0))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    /// Adds the date and time at the end of the text, leaving the rest as it is.
    private func appendStamp() {
        let stamp = Date().formatted(date: .abbreviated, time: .shortened)
        text += (text.isEmpty ? "" : "\n") + stamp
    }

    private func save() {
        var entry = draftEntry
        entry.updatedAt = Date.now
        let previousAudio = original?.audioFileName ?? ""
        onSave(entry)
        // The old recording is removed only now, after the note is saved, so a cancel never leaves a note pointing at a missing file.
        if !previousAudio.isEmpty && previousAudio != audioFileName {
            VoiceNoteFiles.delete(previousAudio)
        }
        dismiss()
    }

    private func startRecording() {
        let fileName = VoiceNoteFiles.newFileName(for: entryID)
        Task {
            do {
                try await recorder.start(fileName: fileName)
                audioFileName = fileName
                status = "Recording…"
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func stopRecording() {
        recorder.stop()
        status = "Voice note saved."
    }

    private func playVoiceNote() {
        do {
            try player.play(fileName: audioFileName)
        } catch {
            status = "Could not play the voice note."
        }
    }

    private func transcribeVoiceNote() {
        let fileName = audioFileName
        Task {
            do {
                let transcript = try await VoiceTranscriber.transcribe(fileName: fileName)
                text = text.isEmpty ? transcript : text + "\n" + transcript
                status = "Added the transcript to the note. Check it before you save."
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func deleteVoiceNote() {
        audioFileName = ""
        status = "Voice note will be removed when you save."
    }

    private func makeDeck() {
        let pairs = JournalStore.cardPairs(from: text)
        guard !pairs.isEmpty else { return }
        let firstLine = text.components(separatedBy: .newlines)
            .first?.trimmingCharacters(in: .whitespaces) ?? ""
        let name = firstLine.isEmpty ? "Notes deck" : String(firstLine.prefix(60))
        let existing = (try? context.fetchCount(FetchDescriptor<Deck>())) ?? 0
        let deck = Deck(name: name, sortOrder: existing)
        context.insert(deck)
        for pair in pairs {
            let card = Flashcard(type: .basic, front: pair.front, back: pair.back)
            context.insert(card)
            card.deck = deck
            _ = card.syncScheduleStates(in: context)
        }
        do {
            try context.save()
            status = "Made a deck named \"\(name)\" with \(pairs.count) cards."
        } catch {
            status = "Could not save the deck: \(error.localizedDescription)"
        }
    }
}
