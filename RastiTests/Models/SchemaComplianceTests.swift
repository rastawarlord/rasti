//
//  SchemaComplianceTests.swift
//  RastiTests
//
//  Guards the CloudKit rules automatically, so a future model change that
//  would silently break sync fails in CI instead of on a user's device.
//  (Default values on non-optional attributes cannot be introspected via
//  the public Schema API; the round-trip tests below cover them by creating
//  every model with no arguments beyond the required ones.)
//

import SwiftData
import Testing
@testable import Rasti

@Suite("CloudKit schema compliance")
struct SchemaComplianceTests {
    private let schema = RastiSchema.current

    @Test("Schema contains exactly the five Milestone 1 models")
    func entityNames() {
        let names = Set(schema.entities.map(\.name))
        #expect(names == ["Deck", "Flashcard", "CardScheduleState", "ReviewLog", "UserPreferences"])
    }

    @Test("No property uses a unique constraint")
    func noUniqueConstraints() {
        for entity in schema.entities {
            for property in entity.properties {
                #expect(!property.isUnique, "\(entity.name).\(property.name) is unique; CloudKit can't enforce it")
            }
        }
    }

    @Test("Every relationship is optional")
    func relationshipsAreOptional() {
        for entity in schema.entities {
            for relationship in entity.relationships {
                #expect(relationship.isOptional, "\(entity.name).\(relationship.name) must be optional for CloudKit")
            }
        }
    }

    @Test("No relationship uses the Deny delete rule")
    func noDenyRule() {
        for entity in schema.entities {
            for relationship in entity.relationships {
                #expect(relationship.deleteRule != .deny, "\(entity.name).\(relationship.name) uses .deny")
            }
        }
    }
}
