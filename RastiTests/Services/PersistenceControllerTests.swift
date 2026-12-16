//
//  PersistenceControllerTests.swift
//  RastiTests
//
//  Covers the in-memory path only. The CloudKit and on-disk branches are
//  never exercised from tests, so the developer's store is never touched.
//

import Foundation
import SwiftData
import Testing
@testable import Rasti

@Suite("Persistence controller")
@MainActor
struct PersistenceControllerTests {
    @Test("CloudKit is switched off for the local-only build")
    func cloudKitOff() {
        #expect(PersistenceController.usesCloudKit == false)
    }

    @Test("In-memory stack reports its mode and can save a deck")
    func inMemoryStack() throws {
        let stack = PersistenceController.makeStack(inMemory: true)
        #expect(stack.mode == .inMemory)

        let context = stack.container.mainContext
        context.insert(Deck(name: "Persistence check"))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Deck>()) == 1)
    }

    @Test("Test runs are detected as hosted by the test bundle")
    func runningTestsFlag() {
        #expect(PersistenceController.isRunningTests)
    }
}
