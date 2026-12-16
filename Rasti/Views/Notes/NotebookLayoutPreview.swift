//
//  NotebookLayoutPreview.swift
//  Rasti
//
//  A preview of a OneNote-style layout. The left sidebar holds the notebooks,
//  with Decks, Summary and Settings under them. The top ribbon has Home, Insert,
//  Draw and View. Uses sample data only. It is shown only when the app starts
//  with the -notebookPreview argument (debug builds), so the Notes tab is unchanged.
//

#if DEBUG
import SwiftUI

private enum PreviewArea: Hashable {
    case notes, decks, summary, settings
}

private struct PreviewSection: Identifiable, Hashable {
    let id: String
    let name: String
    let colorHex: String
    let pages: [PreviewPage]
}

private struct PreviewPage: Identifiable, Hashable {
    let id: String
    let title: String
    let body: String
}

private struct PreviewNotebook: Identifiable, Hashable {
    let id: String
    let name: String
    let sections: [PreviewSection]
}

private let sampleNotebooks: [PreviewNotebook] = [
    PreviewNotebook(id: "study", name: "Study", sections: [
        PreviewSection(id: "bio", name: "Biology", colorHex: "8FE3CF", pages: [
            PreviewPage(id: "b1", title: "Cell structure", body: "Nucleus, mitochondria, membrane.\nDraw the organelles again."),
            PreviewPage(id: "b2", title: "Photosynthesis", body: "Light reactions, then the Calvin cycle."),
        ]),
        PreviewSection(id: "lang", name: "Languages", colorHex: "C3A6FF", pages: [
            PreviewPage(id: "l1", title: "Verb endings", body: "Present tense endings for regular verbs."),
        ]),
    ]),
    PreviewNotebook(id: "work", name: "Work", sections: [
        PreviewSection(id: "meet", name: "Meetings", colorHex: "FFD2B3", pages: [
            PreviewPage(id: "m1", title: "Weekly sync", body: "Agenda: backups, notes import, icon."),
            PreviewPage(id: "m2", title: "Planning", body: "Decide the next release scope."),
        ]),
        PreviewSection(id: "ideas", name: "Ideas", colorHex: "A8E6C1", pages: [
            PreviewPage(id: "i1", title: "Study streaks", body: "Show a streak counter on the summary."),
        ]),
    ]),
]

/// The light lavender app colour, the same value as AppTint.lavender in light mode.
private let previewLavender = Color(hex: "#E6DDF7")

struct NotebookLayoutPreview: View {
    // -ribbonDraw starts the preview on the Draw tab, for screenshots.
    @State private var ribbonTab = CommandLine.arguments.contains("-ribbonDraw") ? "Draw" : "Home"
    @State private var area: PreviewArea = .notes
    @State private var selectedSection: PreviewSection? = sampleNotebooks.first?.sections.first
    @State private var selectedPage: PreviewPage? = sampleNotebooks.first?.sections.first?.pages.first
    @State private var query = ""
    @State private var sidebarShown = true
    @State private var isBold = false
    @State private var isItalic = false
    @State private var isUnderline = false
    @State private var isStrike = false
    @State private var insertedItems: [String] = []
    @State private var selectedTool = "pen"
    @State private var inkHex = "000000"
    @State private var thickness = "0.5 mm"

    var body: some View {
        // The title bar runs the full width at the top; the sidebar sits beneath it.
        VStack(spacing: 0) {
            ribbon
            NavigationSplitView(columnVisibility: visibility) {
                sidebar
            } content: {
                pageList
            } detail: {
                detail
            }
        }
        .background(previewLavender.ignoresSafeArea())
    }

    /// Hiding the sidebar leaves the page list and the page on screen.
    private var visibility: Binding<NavigationSplitViewVisibility> {
        Binding(get: { sidebarShown ? .all : .doubleColumn }, set: { _ in })
    }

    /// With a search, every page in every notebook that matches; otherwise the open section's pages.
    private var visiblePages: [PreviewPage] {
        let term = query.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return selectedSection?.pages ?? [] }
        return sampleNotebooks.flatMap(\.sections).flatMap(\.pages).filter {
            $0.title.localizedCaseInsensitiveContains(term) || $0.body.localizedCaseInsensitiveContains(term)
        }
    }

    // MARK: - Left sidebar: notebooks, then Decks, Summary and Settings

    private var sidebar: some View {
        List {
            ForEach(sampleNotebooks) { notebook in
                Section(notebook.name) {
                    ForEach(notebook.sections) { section in
                        Button {
                            area = .notes
                            selectedSection = section
                            selectedPage = section.pages.first
                        } label: {
                            Label {
                                Text(section.name)
                            } icon: {
                                Circle().fill(Color(hex: section.colorHex)).frame(width: 12, height: 12)
                            }
                        }
                    }
                }
            }
            Section("Rasti") {
                appRow(.decks, "Decks", "rectangle.stack")
                appRow(.summary, "Summary", "chart.bar.xaxis")
                appRow(.settings, "Settings", "gearshape")
            }
        }
        .navigationTitle("Notebooks")
        .toolbarBackground(previewLavender, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .scrollContentBackground(.hidden)
        .background(previewLavender.ignoresSafeArea())
    }

    private func appRow(_ target: PreviewArea, _ title: String, _ symbol: String) -> some View {
        Button { area = target } label: { Label(title, systemImage: symbol) }
    }

    // MARK: - Middle: the pages of the chosen section

    private var pageList: some View {
        Group {
            if area == .notes {
                List(selection: $selectedPage) {
                    ForEach(visiblePages) { page in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(page.title).font(.headline)
                            Text(page.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .tag(page)
                    }
                }
                .searchable(text: $query, prompt: "Search all notes")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { } label: { Label("Add Page", systemImage: "plus") }
                    }
                }
            } else {
                ContentUnavailableView("Rasti", systemImage: "square.grid.2x2")
            }
        }
        .navigationTitle(area == .notes ? (selectedSection?.name ?? "Pages") : "")
        .toolbarBackground(previewLavender, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .scrollContentBackground(.hidden)
        .background(previewLavender.ignoresSafeArea())
    }

    // MARK: - Right: the page, or Decks, Summary and Settings

    @ViewBuilder
    private var detail: some View {
        switch area {
        case .notes: notesDetail
        case .decks: NavigationStack { DeckListView() }
        case .summary: NavigationStack { SummaryView() }
        case .settings: NavigationStack { SettingsView() }
        }
    }

    private var notesDetail: some View {
        VStack(spacing: 0) {
            sectionTabs
            if let page = selectedPage {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(page.title).font(.largeTitle.bold())
                        Text(page.body)
                            .font(.body)
                            .bold(isBold)
                            .italic(isItalic)
                            .underline(isUnderline)
                            .strikethrough(isStrike)
                        ForEach(insertedItems, id: \.self) { item in
                            Text("Inserted: \(item)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // A card edge, so the page reads as its own area.
                .background(Color.white.opacity(0.45), in: .rect(cornerRadius: 12))
                .padding(8)
            } else {
                ContentUnavailableView("No Page", systemImage: "doc")
            }
        }
        .background(previewLavender.ignoresSafeArea())
    }

    /// Coloured tabs, one per section, across the top of the page.
    private var sectionTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(sampleNotebooks.flatMap(\.sections)) { section in
                    Button {
                        area = .notes
                        selectedSection = section
                        selectedPage = section.pages.first
                    } label: {
                        Text(section.name)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(hex: section.colorHex).opacity(selectedSection == section ? 1 : 0.45), in: .rect(cornerRadius: 8))
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
        }
        .background(previewLavender)
    }

    /// The title bar, as in the Mac OneNote app: window buttons, undo, redo and more on the left,
    /// the app name in the middle, and sync and Share on the right.
    private var titleRow: some View {
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                Circle().fill(Color(hex: "#FF5F57")).frame(width: 12, height: 12)
                Circle().fill(Color(hex: "#FEBC2E")).frame(width: 12, height: 12)
                Circle().fill(Color(hex: "#28C840")).frame(width: 12, height: 12)
            }
            Image(systemName: "arrow.uturn.backward")
            Image(systemName: "arrow.uturn.forward")
            Image(systemName: "folder")
            Image(systemName: "arrow.left.circle")
            Image(systemName: "arrow.right.circle")
            Menu {
                Button("Customise toolbar") { }
            } label: {
                Image(systemName: "ellipsis")
            }
            Spacer()
            Text("Rasti").font(.subheadline.weight(.semibold))
            Spacer()
            // The cloud opens Settings, where the GitHub backup is.
            Button { area = .settings } label: {
                Image(systemName: "icloud")
            }
            .buttonStyle(.plain)
            Label("Share", systemImage: "square.and.arrow.up")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color(hex: "#5B2FB8"), in: .capsule)
        }
        .foregroundStyle(.black.opacity(0.75))
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Color.white.opacity(0.55))
    }

    // MARK: - Top ribbon: Home, Insert, Draw, View

    private var ribbon: some View {
        VStack(spacing: 0) {
            titleRow
            // The tab strip: spaced tabs, with the chosen one underlined.
            HStack(spacing: 28) {
                ForEach(["Home", "Insert", "Draw", "View"], id: \.self) { tab in
                    Button { ribbonTab = tab } label: {
                        VStack(spacing: 4) {
                            Text(tab)
                                .font(.subheadline.weight(ribbonTab == tab ? .bold : .regular))
                                .foregroundStyle(.black)
                            Capsule()
                                .fill(ribbonTab == tab ? Color(hex: "#5B2FB8") : .clear)
                                .frame(height: 3)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Label("Tell me", systemImage: "lightbulb")
                    .font(.subheadline)
                    .foregroundStyle(.black.opacity(0.6))
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 2)
            .background(Color.white.opacity(0.55))
            .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
            .overlay(alignment: .bottom) {
                Rectangle().fill(.black.opacity(0.12)).frame(height: 1)
            }
            // The tools for the chosen tab, on their own panel below the title strip.
            Group {
                switch ribbonTab {
                case "Insert": insertRow
                case "Draw": drawRibbon
                case "View": viewRow
                default: homeRow
                }
            }
            .background(Color.white.opacity(0.3))
        }
        .background(previewLavender)
    }

    /// Home: bold, italic, underline and strikethrough.
    private var homeRow: some View {
        HStack(spacing: 4) {
            formatButton("bold", isOn: $isBold)
            formatButton("italic", isOn: $isItalic)
            formatButton("underline", isOn: $isUnderline)
            formatButton("strikethrough", isOn: $isStrike)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func formatButton(_ symbol: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 40, height: 34)
                .background(isOn.wrappedValue ? Color.white.opacity(0.9) : .clear, in: .rect(cornerRadius: 6))
                .foregroundStyle(.black)
        }
        .buttonStyle(.plain)
    }

    /// Insert: file, printout, pictures, screen clipping, audio recording, meeting details, date and time.
    /// Only Date & Time does anything in the preview; the others are placeholders.
    private var insertRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                insertButton("doc", "File")
                insertButton("printer", "Printout")
                insertButton("photo", "Pictures")
                insertButton("camera.viewfinder", "Screen Clipping")
                insertButton("waveform", "Audio Recording")
                insertButton("person.2", "Meeting Details")
                Button {
                    insertedItems.append(Date().formatted(date: .abbreviated, time: .shortened))
                } label: {
                    insertLabel("calendar", "Date & Time")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private func insertButton(_ symbol: String, _ title: String) -> some View {
        Button { } label: { insertLabel(symbol, title) }
            .buttonStyle(.plain)
    }

    private func insertLabel(_ symbol: String, _ title: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.6), in: .rect(cornerRadius: 8))
    }

    /// Draw: text mode, lasso, eraser, pen, marker, highlighter, 20 ink colours, four thicknesses.
    private var drawRibbon: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                drawTool("character.cursor.ibeam", "Text mode", tool: "text")
                drawTool("lasso", "Lasso select", tool: "lasso")
                drawTool("eraser", "Eraser", tool: "eraser")
                drawTool("pencil.tip", "Pen", tool: "pen")
                drawTool("pencil.line", "Marker", tool: "marker")
                drawTool("highlighter", "Highlighter", tool: "highlighter")
            }
            HStack(spacing: 6) {
                ForEach(Self.inkColors, id: \.self) { hex in
                    Button { inkHex = hex } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().stroke(.black.opacity(inkHex == hex ? 0.9 : 0.15), lineWidth: inkHex == hex ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ink colour \(hex)")
                }
            }
            Picker("Thickness", selection: $thickness) {
                ForEach(Self.thicknesses, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func drawTool(_ symbol: String, _ label: String, tool: String) -> some View {
        Button { selectedTool = tool } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 40, height: 34)
                .background(selectedTool == tool ? Color.white.opacity(0.9) : .clear, in: .rect(cornerRadius: 6))
                .foregroundStyle(.black)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// View: show or hide the left sidebar.
    private var viewRow: some View {
        Toggle("Show sidebar", isOn: $sidebarShown)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
    }

    /// The first 20 ink colours, as hex values.
    static let inkColors = [
        "000000", "5B5B5B", "9E9E9E", "FFFFFF", "7A1F1F", "E53935", "FB8C00", "FFD600",
        "C0CA33", "43A047", "00897B", "26C6DA", "1E88E5", "1E3A8A", "5E35B1", "8E24AA",
        "D81B60", "6D4C41", "F4A6C0", "A5D6A7",
    ]
    static let thicknesses = ["0.35 mm", "0.5 mm", "0.7 mm", "1 mm"]
}
#endif
