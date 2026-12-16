//
//  RastiSchema.swift
//  Rasti
//
//  The single list of persistent model types, wrapped in a VersionedSchema
//  and a migration plan from day one.
//
//  Why version from the first commit?
//  * SwiftData can only attach a migration plan to a store whose schema was
//    created as a versioned schema; adding versioning later is itself a
//    migration. Starting at V1 costs nothing.
//  * CloudKit-backed stores only accept *lightweight, additive* changes:
//    new entities, new optional/defaulted properties. Renames and deletions
//    break older app versions that are still syncing the same container.
//    The migration plan documents every schema step in one place.
//
//  When a V2 is needed, copy the current model files into a frozen
//  `RastiSchemaV1` namespace, add `RastiSchemaV2`, and append a
//  `.lightweight` stage below.
//

import Foundation
import SwiftData

enum RastiSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            Deck.self,
            Flashcard.self,
            CardScheduleState.self,
            ReviewLog.self,
            UserPreferences.self,
        ]
    }
}

enum RastiMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [RastiSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// The schema every container in the app (and tests) is built from.
enum RastiSchema {
    static var current: Schema { Schema(versionedSchema: RastiSchemaV1.self) }
}
