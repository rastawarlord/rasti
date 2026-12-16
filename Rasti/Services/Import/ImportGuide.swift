//
//  ImportGuide.swift
//  Rasti
//
//  Import steps differ by the app the data comes from. Each source knows where
//  its data lands in Rasti (a deck or notes), which Rasti button to use, the
//  steps to export from that app, and its limits. `detect` picks the source
//  from a file's name and first bytes, so the app can say which guide applies.
//
//  Export steps were checked on 2026-12-16 against:
//  Quizlet  help.quizlet.com/hc/en-au/articles/360034345672-Exporting-your-sets
//  Anki     docs.ankiweb.net/manual/exporting
//  Evernote help.evernote.com/hc/articles/209005557
//  Keep     Google Takeout (no official schema page; field names seen in exports)
//

import Foundation

enum ImportDestination: String, Sendable {
    case deck
    case notes
}

enum ImportSource: String, CaseIterable, Identifiable, Sendable {
    case quizlet
    case anki
    case tabFile
    case rastiDeck
    case evernote
    case googleKeep
    case markdown
    case document

    var id: String { rawValue }

    var appName: String {
        switch self {
        case .quizlet: "Quizlet"
        case .anki: "Anki"
        case .tabFile: "Spreadsheet or tab file"
        case .rastiDeck: "Rasti deck file"
        case .evernote: "Evernote"
        case .googleKeep: "Google Keep"
        case .markdown: "Obsidian or Markdown"
        case .document: "Word, PDF, RTF, HTML or text"
        }
    }

    var systemImage: String {
        switch self {
        case .quizlet: "doc.on.clipboard"
        case .anki: "rectangle.stack"
        case .tabFile: "tablecells"
        case .rastiDeck: "square.and.arrow.down"
        case .evernote: "note.text"
        case .googleKeep: "lightbulb"
        case .markdown: "number"
        case .document: "doc.richtext"
        }
    }

    var destination: ImportDestination {
        switch self {
        case .quizlet, .anki, .tabFile, .rastiDeck: .deck
        case .evernote, .googleKeep, .markdown, .document: .notes
        }
    }

    /// The Rasti button to use, as the user sees it.
    var rastiPath: String {
        switch self {
        case .quizlet: "Decks, More (…), Import from Quizlet"
        case .anki, .tabFile: "Decks, More (…), Import Anki or Tab File"
        case .rastiDeck: "Decks, More (…), Import Deck File"
        case .evernote, .googleKeep, .markdown, .document: "Notes, the Import button in the note list"
        }
    }

    /// File extensions this source produces. Quizlet is copy and paste, so it has none.
    var fileExtensions: [String] {
        switch self {
        case .quizlet: []
        case .anki: ["txt"]
        case .tabFile: ["txt", "tsv"]
        case .rastiDeck: ["json"]
        case .evernote: ["enex"]
        case .googleKeep: ["json"]
        case .markdown: ["md", "markdown"]
        case .document: ["docx", "pdf", "rtf", "html", "htm", "txt"]
        }
    }

    /// Steps in the other app, then in Rasti. Numbered in the view.
    var steps: [String] {
        switch self {
        case .quizlet:
            [
                "On the Quizlet website, open your library and the set. Only the set's creator can export it.",
                "Open the set's more menu (…) and choose Export.",
                "Keep the defaults: Tab between term and definition, New line between rows. Choose Copy text.",
                "In Rasti, go to \(rastiPath). Paste, check the card count, name the deck, and tap Import.",
            ]
        case .anki:
            [
                "In Anki on a computer, choose File > Export (or the deck's gear > Export).",
                "Pick Notes in Plain Text (.txt). Turn off Include HTML and Include tags.",
                "Save the file, then put it in Files (iCloud Drive, AirDrop or a USB drive).",
                "In Rasti, go to \(rastiPath) and choose the .txt file. It becomes one new deck named after the file.",
            ]
        case .tabFile:
            [
                "Put the front in column A and the back in column B. One card per row.",
                "Export or save as Tab-separated text (.tsv or .txt). Not CSV: Rasti splits only at a tab.",
                "In Rasti, go to \(rastiPath) and choose the file.",
            ]
        case .rastiDeck:
            [
                "In the other copy of Rasti, go to Decks, More (…), Export All Decks, and share the file.",
                "In this copy, go to \(rastiPath) and choose the .json file.",
            ]
        case .evernote:
            [
                "Use the Evernote desktop app on a Mac or PC. Evernote Web and the phone app cannot export.",
                "Select up to 100 notes, or a whole notebook. Right-click and choose Export.",
                "Pick ENEX (.enex) and save the file to Files.",
                "In Rasti, go to \(rastiPath) and choose the .enex file. Each Evernote note becomes one note.",
            ]
        case .googleKeep:
            [
                "Go to takeout.google.com, choose Deselect all, then tick only Keep.",
                "Create the export and download the .zip when Google emails you.",
                "Unzip it. Each note is a .json file (and a matching .html file) in Takeout/Keep.",
                "In Rasti, go to \(rastiPath) and choose the .json files. You can pick several at once.",
            ]
        case .markdown:
            [
                "Obsidian notes are already .md files in your vault folder. Other apps: export as Markdown.",
                "Make the files reachable in Files (iCloud Drive, or Obsidian's vault folder).",
                "In Rasti, go to \(rastiPath) and choose the .md files. Each file becomes one note.",
            ]
        case .document:
            [
                "Save the document as .docx, .pdf, .rtf, .html or .txt.",
                "In Rasti, go to \(rastiPath) and choose the files. Each file becomes one note.",
            ]
        }
    }

    /// What does not come across, so nobody is surprised.
    var limits: [String] {
        switch self {
        case .quizlet:
            ["Rasti cannot pull a set from Quizlet; you copy and paste.",
             "Sets copied from another user cannot be exported until you duplicate them.",
             "Images and audio are not included."]
        case .anki:
            ["Rasti cannot read Anki's .apkg package; use the plain-text export.",
             "Study history is not included; cards start as new.",
             "Only the first two fields are used: front, then back."]
        case .tabFile:
            ["Rows without a tab are skipped."]
        case .rastiDeck:
            ["Study history is not included; cards start as new.",
             "Import adds decks. It never replaces a deck you already have."]
        case .evernote:
            ["Notebook names are not in the file, so the notes have no folder.",
             "Attachments and older note versions are not included."]
        case .googleKeep:
            ["Images, reminders and checklist indentation are not included."]
        case .markdown:
            ["Links between notes stay as plain text."]
        case .document:
            ["Only the text is kept; layout and pictures are not."]
        }
    }

    /// Guesses the source of a file from its name and, when given, its first bytes.
    /// Returns nil when the file is not something Rasti imports.
    static func detect(filename: String, head: String = "") -> ImportSource? {
        let ext = (filename as NSString).pathExtension.lowercased()
        let start = head.trimmingCharacters(in: .whitespacesAndNewlines)
        switch ext {
        case "enex":
            return .evernote
        case "json":
            if start.contains("\"rasti-deck\"") { return .rastiDeck }
            if start.contains("createdTimestampUsec") || start.contains("textContent")
                || start.contains("listContent") { return .googleKeep }
            return nil
        case "md", "markdown":
            return .markdown
        case "tsv":
            return .tabFile
        case "txt":
            // Anki's plain-text export starts with "#separator:tab" style header lines.
            if start.hasPrefix("#separator") || start.hasPrefix("#html") { return .anki }
            if start.contains("\t") { return .tabFile }
            return .document
        case "docx", "pdf", "rtf", "html", "htm":
            return .document
        default:
            return nil
        }
    }

    /// Sources that make decks, then sources that make notes, for the guide list.
    static var forDecks: [ImportSource] { allCases.filter { $0.destination == .deck } }
    static var forNotes: [ImportSource] { allCases.filter { $0.destination == .notes } }
}
