//
//  HowToUseView.swift
//  Rasti
//
//  A guide to every screen, button and known gotcha, plus a top-25 FAQ.
//  Each section drops down. Only features that exist in the app today are listed.
//

import SwiftUI

private struct GuideSection: Identifiable {
    let id = UUID()
    let title: String
    let lines: [String]
}

private struct FAQItem: Identifiable {
    let id = UUID()
    let question: String
    let answer: String
}

struct HowToUseView: View {
    var body: some View {
        Form {
            Section("Guide") {
                ForEach(Self.guide) { section in
                    DisclosureGroup(section.title) {
                        ForEach(section.lines, id: \.self) { line in
                            Text(line)
                        }
                    }
                }
            }

            Section {
                ForEach(Self.faq) { item in
                    DisclosureGroup(item.question) {
                        Text(item.answer)
                    }
                }
            } header: {
                Text("Top 25 questions")
            }

            Section {
                Text("Tell us what you want, or what is broken. Each link opens a new GitHub issue with the title filled in. Posting needs a GitHub account.")
                if let request = Self.newIssueURL(title: "[Feature request] ") {
                    Link("Suggest a feature", destination: request)
                }
                if let bug = Self.newIssueURL(title: "[Bug] ") {
                    Link("Report a problem", destination: bug)
                }
            } header: {
                Text("Send feedback")
            }
        }
        .navigationTitle("How to use Rasti")
        .navigationBarTitleDisplayMode(.inline)
        .appPageBackground()
    }

    /// Where feedback goes. GitHub issues on this repository.
    static let feedbackRepo = "rastawarlord/rasti"

    /// Opens GitHub's new-issue page for the feedback repository, with the title filled in.
    static func newIssueURL(title: String) -> URL? {
        var parts = URLComponents(string: "https://github.com/\(feedbackRepo)/issues/new")
        parts?.queryItems = [URLQueryItem(name: "title", value: title)]
        return parts?.url
    }

    private static let guide: [GuideSection] = [
        GuideSection(title: "Which import to use", lines: [
            "The file you bring in decides which import to use. Pick the row for the app you exported from.",
            "Evernote: export as .enex. Use Import in the note list. One note per Evernote note.",
            "Google Keep: export through Google Takeout as .json. Use Import in the note list.",
            "Obsidian or any Markdown app: export as .md. Use Import in the note list.",
            "Anki: export as Notes in Plain Text (.txt). Use Decks, More, Import Anki or Tab File. Each card is one line.",
            "Quizlet: copy the set from its Export box. Use Decks, More, Import from Quizlet, then paste.",
            "Another Rasti app: export as a deck file (.json). Use Decks, More, Import Deck File.",
            "Word, PDF, RTF, HTML or plain text: use Import in the note list. Each file becomes one note.",
        ]),
        GuideSection(title: "Getting around", lines: [
            "iPad: the left column lists All Notes, your notebooks, then Decks, Summary and Settings. Choosing a notebook shows its note list in the middle. Choosing a note opens it on the right.",
            "iPhone: the Home screen has four rows: Notebooks, Decks, Summary and Settings. Notebooks opens your notebooks, then a note list. Tapping a note opens it in an editor sheet.",
            "The View tab on iPad has Show sidebar, which hides or shows the left column.",
        ]),
        GuideSection(title: "Notes: creating, editing and saving", lines: [
            "To create a note, tap New Note (the pencil icon, top right). The editor opens.",
            "Title is optional. A note without a title shows as Untitled in the list.",
            "Text is the body of the note. Type freely.",
            "Folder puts the note in a notebook. Type a name to create or join one. See Notebooks below.",
            "Card colour sets the tint of the note's row. Tap a circle to choose it. A grey ring means no colour.",
            "Font size is a stepper from 12 to 32. Font style is Default, Serif or Mono. Font colour is a row of circles.",
            "Save keeps the note. It is greyed out until the note has some text. Cancel leaves the editor. On iPad, Cancel also drops unsaved edits.",
            "To change a note, tap it in the list, edit, and tap Save.",
            "To delete a note, swipe left on its row and tap Delete. This also deletes the note's voice recording.",
            "To search, type in the Search notes field above the list. It matches titles and text.",
        ]),
        GuideSection(title: "Voice: voice to text and voice notes", lines: [
            "Record voice note (microphone icon) starts a recording in the editor. Tap Stop recording to finish.",
            "Play voice note plays the recording back.",
            "Transcribe turns the recording into text and adds it to the end of the note. Check the text before you tap Save.",
            "Delete voice note marks the recording for removal. It is removed when you tap Save. Cancel keeps it.",
            "A regular voice note is just the recording. Nothing is typed. Use Transcribe if you want the words as text.",
        ]),
        GuideSection(title: "Cards from notes", lines: [
            "Make deck from these lines is a button in the note editor. Each line written as front :: back becomes a flashcard. The button is greyed out until at least one such line exists.",
            "Example line: Mitochondria :: The powerhouse of the cell.",
            "Lines without :: stay as normal note text.",
        ]),
        GuideSection(title: "Cards: creating from scratch and studying", lines: [
            "Decks: tap New Deck (the plus button) on the Decks screen. Fill in Name and an optional Description. Choose a Colour theme (Standard, Tinted or Filled) and a surface style.",
            "Open a deck and tap Add Card. Choose a card type: Basic, Reversible (Two-Way), Cloze Deletion or Multiple Choice.",
            "Study styles: pick one style, or several to mix them. Options are Classic Flip, Swipe, Quiz, Multiple Choice and Matching. Cards rotate through the styles you pick.",
            "Start Studying begins a session. Rate each card Again, Hard, Good or Easy. SM-2 sets when each card comes back.",
            "Deck Settings opens the deck's name, description and colour.",
        ]),
        GuideSection(title: "Notebooks", lines: [
            "To add a notebook, type a new name in a note's Folder field and tap Save. The notebook then appears in the sidebar.",
            "A notebook has one property: its name. Each note in it has its own colour and text settings.",
            "There is no rename or delete button for a notebook. To rename it, edit the Folder field of each note in it. A notebook disappears once no note uses its name.",
            "All Notes shows every note. No folder shows notes that have no notebook.",
        ]),
        GuideSection(title: "Importing notes", lines: [
            "Import (the Import button in the note list) opens the Files app. You can choose several files at once.",
            "Accepted note files: .txt and .md (one note per file), .pdf, .rtf, .docx, .html and .htm, a Google Keep export in .json, and an Evernote export in .enex (one note per Evernote note).",
            "A note already in the app, with the same title and creation time, is skipped, so importing the same file twice does not duplicate it.",
            "Files that cannot be read are named in the message after the import.",
        ]),
        GuideSection(title: "Importing decks", lines: [
            "Import Deck File (in Decks, More) reads a Rasti deck file (.json) made by Export All Decks.",
            "Import from Quizlet (in Decks, More) takes text copied from Quizlet's Export box.",
            "Add Starter Deck (in Decks, More) adds the bundled starter deck, once.",
            "Import Anki or Tab File (in Decks, More) makes one new deck from a file. Each line is a card: front, a tab, then back. Anki's Notes in Plain Text export works as it is.",
        ]),
        GuideSection(title: "Quizlet: step by step", lines: [
            "1. In Quizlet, open the set. Choose Export.",
            "2. Keep the default separators: a tab between term and definition, and a new line between cards.",
            "3. Copy the text.",
            "4. In Rasti, go to Decks, tap More (…), choose Import from Quizlet, and paste into the box.",
            "5. Check the card count, give the deck a name, then tap Import.",
            "If you changed the row separator in Quizlet's Export box, type that same separator into the row separator field. Leave it empty otherwise.",
            "Rasti splits a term from its definition only at a tab. It never uses a comma or a dash, because those often appear inside definitions. Rasti cannot pull a set from Quizlet itself, so you always copy and paste.",
        ]),
        GuideSection(title: "Exporting", lines: [
            "Export and copy for a note: on iPad, use the Share menu in the notebook's top bar. On iPhone, press and hold a note in the list.",
            "The options are Export as Markdown, Export as PDF and Copy text. The share sheet can send the file to AirDrop, Files, Mail and other apps.",
            "Export All Decks (in Decks, More) makes one Rasti deck file (.json) of every deck. Save it to Files, iCloud Drive or another cloud app from the share sheet.",
        ]),
        GuideSection(title: "Summary", lines: [
            "Summary has three parts: Today, Waiting now, and By deck.",
            "By deck lists each deck with its new, learning and due counts.",
        ]),
        GuideSection(title: "Settings", lines: [
            "Appearance: the theme (light, dark or automatic).",
            "App colour changes buttons, switches, highlights and page backgrounds. It is saved on each device, so choose it on your iPhone and again on your iPad. Light lavender purple is the lavender option.",
            "Daily limits sets how many cards you study each day.",
            "Scheduling (SM-2) sets the spacing values. Values outside safe ranges are corrected automatically when used.",
            "Study sets the default study style, the card order, auto-show hints, swipe gestures and haptics.",
            "GitHub backup: paste a GitHub token into the field and tap Save token. The token stays in the iOS Keychain and is sent only to api.github.com. Automatic backup can be Off, Daily or Weekly, and it starts on Daily. Back up decks now starts a backup at once.",
            "Storage: your data is saved on this device. Export All Decks makes a copy you can keep.",
            "About: How to use Rasti, this guide.",
        ]),
        GuideSection(title: "Other apps", lines: [
            "Quizlet: copy and paste, as described above. No file download or API is available.",
            "Evernote: in Evernote, select the notes and export them as .enex. In Rasti, use Import in the note list. Notebook names are not in the file, so the notes have no folder.",
            "Anki: in Anki, choose File > Export, pick Notes in Plain Text (.txt), and keep Include HTML off. In Rasti, go to Decks, More, Import Anki or Tab File. Rasti cannot read Anki's .apkg package, so use the plain-text export.",
            "Obsidian: notes are Markdown (.md) files, so import them with the Import button in the note list.",
            "Plain text, Markdown, PDF, RTF, Word (.docx), HTML and Google Keep JSON: import as notes, as described above.",
            "What each app exports is not checked here. Try a small export first.",
        ]),
        GuideSection(title: "Good to know", lines: [
            "Bold, italic, underline and strikethrough are not in the editor yet. Markdown marks are the planned approach.",
            "Insert > Date & Time (iPad) adds the date and time to the note. Insert's other buttons, Draw and most Home buttons are placeholders.",
            "Changes to a note are saved only when you tap Save. On iPad, moving to another note saves the one you were editing.",
            "The app colour is set on each device.",
        ]),
    ]

    private static let faq: [FAQItem] = [
        FAQItem(question: "1. How do I create a note?", answer: "Tap New Note (the pencil icon, top right), type your text, and tap Save."),
        FAQItem(question: "2. Why is Save greyed out?", answer: "Save needs some text in the note. Type something first."),
        FAQItem(question: "3. What does Cancel do?", answer: "It leaves the editor. On iPad it also drops any unsaved edits."),
        FAQItem(question: "4. How do I make a notebook?", answer: "Type a new name in a note's Folder field and tap Save. The notebook then appears in the sidebar."),
        FAQItem(question: "5. Can I rename or delete a notebook?", answer: "Not with a button. Edit the Folder field of each note in it. A notebook disappears once no note uses its name."),
        FAQItem(question: "6. How do I delete a note?", answer: "Swipe left on the note's row and tap Delete. Its voice recording is deleted too."),
        FAQItem(question: "7. How do I search my notes?", answer: "Type in the Search notes field above the list. It matches titles and text."),
        FAQItem(question: "8. How do I record a voice note?", answer: "In the editor, tap Record voice note. Tap Stop recording to finish, then Save."),
        FAQItem(question: "9. How do I turn a voice note into text?", answer: "Tap Transcribe. The text is added to the end of the note. Check it, then tap Save."),
        FAQItem(question: "10. How do I remove a voice recording?", answer: "Tap Delete voice note. It is removed when you tap Save. Cancel keeps it."),
        FAQItem(question: "11. How do I add the date and time?", answer: "On iPad, open the Insert tab and choose Date & Time. It is added to the end of the open note. Tap Save to keep it."),
        FAQItem(question: "12. Why do Bold and Italic do nothing?", answer: "Formatting is not built yet. Markdown marks are the planned approach."),
        FAQItem(question: "13. How do I make flashcards from a note?", answer: "Write lines as front :: back, then tap Make deck from these lines in the editor."),
        FAQItem(question: "14. How do I make a deck?", answer: "On the Decks screen, tap New Deck. Enter a name and optional description."),
        FAQItem(question: "15. How do I add a card to a deck?", answer: "Open the deck, tap Add Card, and choose a card type."),
        FAQItem(question: "16. Which card types are there?", answer: "Basic, Reversible (Two-Way), Cloze Deletion and Multiple Choice."),
        FAQItem(question: "17. How do I study?", answer: "Open a deck and tap Start Studying. Rate each card Again, Hard, Good or Easy."),
        FAQItem(question: "18. What are the study styles?", answer: "Classic Flip, Swipe, Quiz, Multiple Choice and Matching. Pick one, or several to mix."),
        FAQItem(question: "19. How do I import from Quizlet?", answer: "In Quizlet, choose Export and copy the text. In Rasti, go to Decks, More, Import from Quizlet, paste, and tap Import."),
        FAQItem(question: "20. Why does a comma or dash not split my card?", answer: "Rasti splits only at a tab, because commas and dashes often appear inside definitions."),
        FAQItem(question: "21. Can Rasti pull my Quizlet sets itself?", answer: "No. Quizlet offers no file download or API for this, so you copy and paste."),
        FAQItem(question: "22. Which note files can I import?", answer: "Use the Import button for .txt, .md, .pdf, .rtf, .docx, .html, .htm, Google Keep .json and Evernote .enex files."),
        FAQItem(question: "23. How do I export a note?", answer: "On iPad, use the Share menu. On iPhone, press and hold the note. Choose Export as Markdown, Export as PDF or Copy text."),
        FAQItem(question: "24. How do I back up my decks?", answer: "Export All Decks in the Decks More menu makes a file. GitHub backup in Settings can also back up, and it starts on Daily."),
        FAQItem(question: "25. Why does the app colour differ between my devices?", answer: "The app colour is saved on each device. Set it on your iPhone and again on your iPad."),
    ]
}
