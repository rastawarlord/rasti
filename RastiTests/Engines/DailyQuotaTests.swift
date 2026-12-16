//
//  DailyQuotaTests.swift
//  RastiTests
//

import Testing
@testable import Rasti

@Suite("Daily quota")
struct DailyQuotaTests {
    @Test("Unlimited (nil) stays unlimited however much was done")
    func unlimited() {
        #expect(DailyQuota.remaining(limit: nil, completedToday: 0) == nil)
        #expect(DailyQuota.remaining(limit: nil, completedToday: 10_000) == nil)
    }

    @Test("Remaining count never goes negative", arguments: [
        (20, 0, 20), (20, 5, 15), (20, 20, 0), (20, 25, 0), (0, 0, 0),
    ])
    func finiteLimits(limit: Int, done: Int, expected: Int) {
        #expect(DailyQuota.remaining(limit: limit, completedToday: done) == expected)
    }

    @Test("Negative completed counts are treated as zero")
    func negativeCount() {
        #expect(DailyQuota.remaining(limit: 5, completedToday: -3) == 5)
    }
}
