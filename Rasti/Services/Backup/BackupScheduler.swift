//
//  BackupScheduler.swift
//  Rasti
//
//  Runs the GitHub backup in the background on a daily or weekly schedule.
//  iOS decides the exact time. It may run late or skip a day, and only when
//  the phone has network, power and Background App Refresh is on.
//

import BackgroundTasks
import Foundation
import SwiftData

enum BackupScheduler {
    static func register(container: ModelContainer) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: BackupService.taskID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else { return }
            handle(refresh, container: container)
        }
    }

    /// Asks iOS for the next run, or cancels it when the schedule is Off.
    static func scheduleNext() {
        let schedule = UserDefaults.standard.string(forKey: BackupService.scheduleKey) ?? "daily"
        guard schedule != "off" else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: BackupService.taskID)
            return
        }
        let interval: TimeInterval = schedule == "weekly" ? 7 * 24 * 3600 : 24 * 3600
        let request = BGAppRefreshTaskRequest(identifier: BackupService.taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: interval)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// Carries the background task into the async work. iOS hands it over once,
    /// and only this handler completes it, so the unchecked hand-off is safe.
    private struct TaskBox: @unchecked Sendable {
        let task: BGAppRefreshTask
        let container: ModelContainer
    }

    private static func handle(_ task: BGAppRefreshTask, container: ModelContainer) {
        scheduleNext()
        let box = TaskBox(task: task, container: container)
        let work = Task {
            let succeeded = await runScheduled(container: box.container)
            box.task.setTaskCompleted(success: succeeded)
        }
        task.expirationHandler = { work.cancel() }
    }

    private static func runScheduled(container: ModelContainer) async -> Bool {
        guard let token = KeychainStore.read(account: GitHubBackup.tokenAccount) else { return false }
        let defaults = UserDefaults.standard
        let owner = (defaults.string(forKey: "github.owner") ?? "rastawarlord").trimmingCharacters(in: .whitespaces)
        let repo = (defaults.string(forKey: "github.repo") ?? "rasti-decks").trimmingCharacters(in: .whitespaces)
        let context = ModelContext(container)
        guard let decks = try? context.fetch(FetchDescriptor<Deck>(sortBy: [SortDescriptor(\.name)])),
              !decks.isEmpty else { return false }
        let stamp = Date.now.formatted(date: .abbreviated, time: .shortened)
        do {
            let deckData = try DeckExchange.export(decks: decks)
            _ = try await BackupService.runBackup(deckData: deckData, deckCount: decks.count,
                                                  owner: owner, repo: repo,
                                                  token: token, stamp: stamp)
            _ = await ProgressSync.backupNow(container: container)
            return true
        } catch {
            return false
        }
    }
}
