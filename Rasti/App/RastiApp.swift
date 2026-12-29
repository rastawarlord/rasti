//
//  RastiApp.swift
//  Rasti
//
//  Entry point. Replace the RastiApp.swift Xcode generated with this file.
//  Creates the persistence stack once and injects its container into the
//  SwiftUI environment, so every @Query and @Environment(\.modelContext)
//  below shares one main context.
//

import SwiftData
import SwiftUI

@main
struct RastiApp: App {
    private let stack: PersistenceStack

    @Environment(\.scenePhase) private var scenePhase

    init() {
        let stack = PersistenceController.makeStack()
        self.stack = stack
        BackupScheduler.register(container: stack.container)
        BackupScheduler.scheduleNext()
    }

    var body: some Scene {
        WindowGroup {
            RootView(persistenceMode: stack.mode)
                .task {
                    // Order matters: restore progress first (fresh install), then seed and import, then back up.
                    _ = await ProgressSync.restoreIfEmpty(container: stack.container)
                    DeckSeeder.run(into: stack.container.mainContext)
                    DeckAutoImport.run(into: stack.container.mainContext)
                    _ = await ProgressSync.backupNow(container: stack.container)
                }
        }
        .modelContainer(stack.container)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { BackupScheduler.scheduleNext() }
            if phase == .active { DeckAutoImport.run(into: stack.container.mainContext) }
        }
    }
}
