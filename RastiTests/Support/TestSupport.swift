//
//  TestSupport.swift
//  RastiTests
//
//  Every test gets its own in-memory, CloudKit-free container, so tests are
//  isolated, parallel-safe and never touch the developer's iCloud account.
//  Tests run on the main actor because they use `container.mainContext`.
//

import Foundation
import SwiftData
@testable import Rasti

@MainActor
struct TestStore {
    /// Held strongly: a ModelContext must not outlive its container.
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() {
        container = PersistenceController.makeInMemoryContainer()
    }

    func count<T: PersistentModel>(_ type: T.Type) throws -> Int {
        try context.fetchCount(FetchDescriptor<T>())
    }
}

/// A fixed clock so date-based assertions are deterministic.
enum TestClock {
    static let reference = Date(timeIntervalSinceReferenceDate: 800_000_000)
}
