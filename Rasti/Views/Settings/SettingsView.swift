//
//  SettingsView.swift
//  Rasti
//
//  Edits the single synced UserPreferences record. Every control writes
//  straight to the model; the SM-2 values are clamped by SchedulerSettings
//  when the scheduler reads them.
//

import SwiftData
import SwiftUI

struct SettingsView: View {
    @AppStorage(AppTint.storageKey) private var appTintRaw = AppTint.launchTint.rawValue
    @Environment(\.modelContext) private var context
    @Query private var preferences: [UserPreferences]

    private var prefs: UserPreferences? { UserPreferences.canonical(among: preferences) }

    var body: some View {
        NavigationStack {
            Group {
                if let prefs {
                    form(prefs)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .appPageBackground()
            .task {
                _ = try? UserPreferences.fetchOrCreate(in: context)
            }
        }
    }

    @ViewBuilder
    private func form(_ p: UserPreferences) -> some View {
        Form {
            FoldSection(title: "Appearance") {
                Picker("Theme", selection: Bindable(p).appearance) {
                    ForEach(AppearanceMode.allCases) { Text($0.displayName).tag($0) }
                }
            }

            FoldSection(title: "App colour", footer: "Changes the colour of buttons, switches, highlights and page backgrounds across the app.") {
                ForEach(AppTint.allCases) { option in
                    Button {
                        appTintRaw = option.rawValue
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(option.color ?? Color.accentColor)
                                .frame(width: 26, height: 26)
                            Text(option.displayName)
                            Spacer()
                            Text("Sample")
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background((option.color ?? Color.accentColor).opacity(0.25), in: Capsule())
                            if appTintRaw == option.rawValue {
                                Image(systemName: "checkmark").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            FoldSection(title: "Daily limits") {
                Toggle("Unlimited new cards", isOn: Bindable(p).newCardsUnlimited)
                if !p.newCardsUnlimited {
                    Stepper("New cards per day: \(p.newCardsPerDay)", value: Bindable(p).newCardsPerDay, in: 0...9999)
                }
                Toggle("Unlimited reviews", isOn: Bindable(p).reviewsUnlimited)
                if !p.reviewsUnlimited {
                    Stepper("Reviews per day: \(p.reviewsPerDay)", value: Bindable(p).reviewsPerDay, in: 0...99999, step: 10)
                }
                Stepper("Day starts at \(p.dayStartHour):00", value: Bindable(p).dayStartHour, in: 0...23)
            }

            FoldSection(title: "Scheduling (SM-2)", footer: "Values outside safe ranges are corrected automatically when used.") {
                LabeledContent("Starting ease") {
                    TextField("", value: Bindable(p).startingEase, format: .number.precision(.fractionLength(2)))
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                LabeledContent("Minimum ease") {
                    TextField("", value: Bindable(p).minimumEase, format: .number.precision(.fractionLength(2)))
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                LabeledContent("Graduating interval (days)") {
                    TextField("", value: Bindable(p).graduatingIntervalDays, format: .number)
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                LabeledContent("Easy interval (days)") {
                    TextField("", value: Bindable(p).easyIntervalDays, format: .number)
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                LabeledContent("Easy bonus") {
                    TextField("", value: Bindable(p).easyBonus, format: .number.precision(.fractionLength(2)))
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                LabeledContent("Hard multiplier") {
                    TextField("", value: Bindable(p).hardIntervalMultiplier, format: .number.precision(.fractionLength(2)))
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                LabeledContent("Maximum interval (days)") {
                    TextField("", value: Bindable(p).maximumIntervalDays, format: .number)
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 80)
                }
                Toggle("Show interval previews", isOn: Bindable(p).showsIntervalPreviews)
            }

            FoldSection(title: "Study") {
                Picker("Default style", selection: Bindable(p).defaultStudyModeRaw) {
                    ForEach(StudyMode.allCases) { Text($0.displayName).tag($0.rawValue) }
                }
                Picker("Card order", selection: Bindable(p).cardOrderRaw) {
                    ForEach(CardOrder.allCases) { Text($0.displayName).tag($0.rawValue) }
                }
                Toggle("Auto-show hints", isOn: Bindable(p).autoShowsHints)
                Toggle("Swipe gestures", isOn: Bindable(p).swipeGesturesEnabled)
                Toggle("Haptics", isOn: Bindable(p).hapticsEnabled)
            }

            FoldSection(title: "GitHub backup", footer: "Keeps a copy of all decks in a private repository you own. The token stays in the iOS Keychain and is only sent to api.github.com. Automatic backup runs in the background once a token is saved. It is Daily by default, and you can choose Weekly or Off. Back up decks now runs one at once.") {
                GitHubBackupRows()
            }

            FoldSection(title: "About") {
                NavigationLink("How to use Rasti") { HowToUseView() }
                NavigationLink("Import from another app") { ImportGuideView(showsDoneButton: false) }
            }

            FoldSection(title: "Storage") {
                LabeledContent("Saved to", value: "This iPhone")
                Text("Back up with Decks, More, Export All Decks. The file can go to Files, iCloud Drive, Dropbox or Google Drive from the share sheet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("iCloud sync is not set up yet. It needs your Apple developer account.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .onDisappear { p.touch(); try? context.save() }
    }
}
