//
//  RootView.swift
//  Rasti
//
//  Top-level tabs: Decks, Summary, and Settings. Appearance comes from the
//  stored UserPreferences; until that loads, the app starts in Dark Mode.
//

import SwiftData
import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case notes
    case decks
    case summary
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .decks: "Decks"
        case .notes: "Notes"
        case .summary: "Summary"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .decks: "rectangle.stack"
        case .notes: "note.text"
        case .summary: "chart.bar.xaxis"
        case .settings: "gearshape"
        }
    }
}

struct RootView: View {
    let persistenceMode: PersistenceMode

    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \UserPreferences.createdAt) private var preferences: [UserPreferences]
    @State private var section: AppSection? = .notes
    @AppStorage(AppTint.storageKey) private var appTintRaw = AppTint.launchTint.rawValue

    private var appearance: AppearanceMode {
        UserPreferences.canonical(among: preferences)?.appearance ?? .dark
    }

    var body: some View {
        // iPhone gets a home screen with four areas. iPad keeps the sidebar workspace,
        // where the sidebar holds the notebooks, then Decks, Summary and Settings.
        Group {
            if sizeClass == .compact {
                PhoneHomeView()
            } else {
                NotesWorkspaceView()
            }
        }
        .preferredColorScheme(appearance.colorScheme)
        .tint((AppTint(rawValue: appTintRaw) ?? .standard).accent(for: colorScheme) ?? .accentColor)
        .background(
            (AppTint(rawValue: appTintRaw)?.background(for: colorScheme) ?? Color.clear)
                .ignoresSafeArea()
        )
        .safeAreaInset(edge: .top) {
            if persistenceMode == .inMemory {
                Text("Storage is unavailable. Changes will not be saved.")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(6)
                    .background(.orange)
            }
        }
        .task {
            // Rasti always opens in light lavender.
            let prefs = try? UserPreferences.fetchOrCreate(in: modelContext)
            AppTint.applyLaunchLook(preferences: prefs)
            try? modelContext.save()
        }
    }

    /// iPhone: bottom tabs.
    private var tabLayout: some View {
        TabView {
            NotesView()
                .tabItem { Label(AppSection.notes.title, systemImage: AppSection.notes.systemImage) }
            DeckListView()
                .tabItem { Label(AppSection.decks.title, systemImage: AppSection.decks.systemImage) }
            SummaryView()
                .tabItem { Label(AppSection.summary.title, systemImage: AppSection.summary.systemImage) }
            SettingsView()
                .tabItem { Label(AppSection.settings.title, systemImage: AppSection.settings.systemImage) }
        }
    }

    /// iPad (regular width): sidebar for sections, detail for the chosen one.
    private var splitLayout: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $section) { item in
                Label(item.title, systemImage: item.systemImage)
                    .tag(item)
            }
            .navigationTitle("Rasti")
        } detail: {
            switch section ?? .notes {
            case .decks: DeckListView()
            case .notes: NotesView()
            case .summary: SummaryView()
            case .settings: SettingsView()
            }
        }
    }
}

#Preview {
    RootView(persistenceMode: .inMemory)
        .modelContainer(PersistenceController.makeInMemoryContainer())
}
