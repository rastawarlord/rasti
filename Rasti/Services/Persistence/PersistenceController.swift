//
//  PersistenceController.swift
//  Rasti
//
//  Builds the app's single ModelContainer.
//
//  Strategy, in order:
//  1. CloudKit-mirrored store in the user's PRIVATE database. When the user
//     is signed out of iCloud this still works: the store is a normal local
//     SQLite file and mirroring simply stays idle until an account appears,
//     then uploads everything. That is the "no login gate" behaviour.
//  2. Local-only store at the SAME file. Used only if step 1 throws (missing
//     entitlement in a dev build, an invalid schema, CloudKit unavailable on
//     the platform). Same file, so no data is stranded.
//  3. In-memory store. Last resort so the app launches instead of crashing;
//     `mode` tells the UI to warn that changes won't persist.
//
//  Unit tests and SwiftUI previews never touch iCloud: they get step 3.
//

import Foundation
import OSLog
import SwiftData

enum PersistenceMode: String, Sendable {
    case cloudKit
    case localOnly
    case inMemory
}

struct PersistenceStack {
    let container: ModelContainer
    let mode: PersistenceMode
}

enum PersistenceController {
    private static let logger = Logger(subsystem: "com.rastawarlord.rasti", category: "Persistence")

    /// True when launched as the host app of a unit-test bundle.
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// CloudKit sync is off by decision (local-only storage). Flip to true only
    /// after the iCloud capability and container exist in the signed app.
    static let usesCloudKit = false

    static func makeStack(inMemory: Bool = isRunningTests) -> PersistenceStack {
        let schema = RastiSchema.current

        if inMemory {
            return PersistenceStack(container: makeInMemoryContainer(schema: schema), mode: .inMemory)
        }

        if usesCloudKit { do {
            let cloud = ModelConfiguration(
                AppConstants.storeName,
                schema: schema,
                cloudKitDatabase: .private(AppConstants.cloudKitContainerIdentifier)
            )
            let container = try ModelContainer(
                for: schema,
                migrationPlan: RastiMigrationPlan.self,
                configurations: cloud
            )
            return PersistenceStack(container: container, mode: .cloudKit)
        } catch {
            logger.error("CloudKit store failed, falling back to local: \(error.localizedDescription, privacy: .public)")
        } }

        do {
            let local = ModelConfiguration(
                AppConstants.storeName,
                schema: schema,
                cloudKitDatabase: .none
            )
            let container = try ModelContainer(
                for: schema,
                migrationPlan: RastiMigrationPlan.self,
                configurations: local
            )
            return PersistenceStack(container: container, mode: .localOnly)
        } catch {
            logger.fault("Local store failed, using in-memory store: \(error.localizedDescription, privacy: .public)")
        }

        return PersistenceStack(container: makeInMemoryContainer(schema: schema), mode: .inMemory)
    }

    /// Fresh, isolated, CloudKit-free container. Used by tests and previews.
    static func makeInMemoryContainer(schema: Schema = RastiSchema.current) -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            // An in-memory store can only fail if the schema itself is
            // invalid, which is a programmer error caught by the unit tests.
            fatalError("Could not create in-memory ModelContainer: \(error)")
        }
    }
}
