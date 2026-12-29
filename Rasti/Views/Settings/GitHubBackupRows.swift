//
//  GitHubBackupRows.swift
//  Rasti
//
//  Settings rows for the optional GitHub backup. The token is saved to the
//  Keychain. Nothing goes to GitHub until the user presses Back up decks now.
//

import SwiftData
import SwiftUI

struct GitHubBackupRows: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Deck.name) private var decks: [Deck]
    @AppStorage("github.owner") private var owner = "rastawarlord"
    @AppStorage("github.repo") private var repo = "rasti-decks"
    @AppStorage(BackupService.scheduleKey) private var schedule = "daily"
    @State private var tokenInput = ""
    @State private var hasToken = KeychainStore.read(account: GitHubBackup.tokenAccount) != nil
    @State private var status = ""
    @State private var working = false

    var body: some View {
        LabeledContent("Owner") {
            TextField("owner", text: $owner)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        LabeledContent("Repository") {
            TextField("repository", text: $repo)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }

        if hasToken {
            LabeledContent("Token", value: "Saved in Keychain")
            Button("Remove token", role: .destructive) {
                KeychainStore.delete(account: GitHubBackup.tokenAccount)
                hasToken = false
                status = "Token removed."
            }
        } else {
            SecureField("Paste token", text: $tokenInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Save token") { saveToken() }
                .disabled(tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }

        Picker("Automatic backup", selection: $schedule) {
            Text("Off").tag("off")
            Text("Daily").tag("daily")
            Text("Weekly").tag("weekly")
        }
        .onChange(of: schedule) { BackupScheduler.scheduleNext() }

        Button {
            Task { await backup() }
        } label: {
            Label(working ? "Backing up…" : "Back up decks now", systemImage: "arrow.up.doc")
        }
        .disabled(!hasToken || working || decks.isEmpty)

        if !hasToken {
            Text("The backup button stays greyed out until a token is saved on this iPhone. Paste your GitHub token in the field above and tap Save token.")
                .font(.footnote)
                .foregroundStyle(.orange)
        } else if decks.isEmpty {
            Text("Nothing to back up yet. Add a deck first.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if !status.isEmpty {
            Text(status)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        Text("Automatic backup runs when iOS allows, not at an exact time. It can run late or skip a day. It needs network, power and Background App Refresh turned on for Rasti in iPhone Settings. The token is read from the Keychain in the background, so it may not run while the phone is locked.")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func saveToken() {
        let trimmed = tokenInput.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try KeychainStore.save(trimmed, account: GitHubBackup.tokenAccount)
            tokenInput = ""
            hasToken = true
            status = "Token saved."
        } catch {
            status = error.localizedDescription
        }
    }

    private func backup() async {
        guard let token = KeychainStore.read(account: GitHubBackup.tokenAccount) else {
            status = "No token found in the Keychain. Save the token again."
            return
        }
        working = true
        defer { working = false }
        do {
            let stamp = Date.now.formatted(date: .abbreviated, time: .shortened)
            let deckData = try DeckExchange.export(decks: decks)
            let result = try await BackupService.runBackup(
                deckData: deckData, deckCount: decks.count,
                owner: owner.trimmingCharacters(in: .whitespaces),
                repo: repo.trimmingCharacters(in: .whitespaces),
                token: token, stamp: stamp)
            status = "Backed up \(result.decks) deck(s) and \(result.notes) note(s) to \(owner)/\(repo)."
                + (result.skippedAudio > 0 ? " \(result.skippedAudio) voice note(s) were over 1 MB and not uploaded." : "")
            status += " " + progressStatus(await ProgressSync.backupNow(container: modelContext.container))
        } catch {
            status = error.localizedDescription
        }
    }

    private func progressStatus(_ outcome: ProgressSync.BackupOutcome) -> String {
        switch outcome {
        case .noToken: "Progress was not saved: no token."
        case .unchanged: "Progress is already up to date."
        case .uploaded(let s): "Progress saved: \(s.logCount) reviews, \(s.cardCount) cards."
        case .skippedRemoteNewer(let s): "Progress not saved: the backup already has newer progress (\(s.logCount) reviews)."
        case .failed(let message): "Progress not saved: \(message)"
        }
    }
}
