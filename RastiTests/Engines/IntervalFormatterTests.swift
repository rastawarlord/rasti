//
//  IntervalFormatterTests.swift
//  RastiTests
//

import Testing
@testable import Rasti

@Suite("Interval labels")
struct IntervalFormatterTests {
    @Test("Sub-minute and non-finite values read as < 1m", arguments: [0.0, 1, 30, 59, .nan])
    func subMinute(seconds: Double) {
        #expect(IntervalFormatter.label(seconds: seconds) == "< 1m")
    }

    private static let unitCases: [(Double, String)] = [
        (60.0, "1m"),
        (600.0, "10m"),
        (3_600.0, "1h"),
        (82_800.0, "23h"),
        (86_400.0, "1d"),
        (345_600.0, "4d"),
        (2_505_600.0, "29d"),
        (2_592_000.0, "1mo"),
        (3_110_400.0, "1.2mo"),
    ]

    @Test("Minute, hour, day and month units", arguments: unitCases)
    func units(seconds: Double, expected: String) {
        #expect(IntervalFormatter.label(seconds: seconds) == expected)
    }

    @Test("Years use one decimal place", arguments: [
        (365 * 86_400.0, "1y"),
        (547.5 * 86_400.0, "1.5y"),
    ])
    func years(seconds: Double, expected: String) {
        #expect(IntervalFormatter.label(seconds: seconds) == expected)
    }

    @Test("oneDecimal drops a trailing .0")
    func oneDecimal() {
        #expect(IntervalFormatter.oneDecimal(2.0) == "2")
        #expect(IntervalFormatter.oneDecimal(1.23) == "1.2")
        #expect(IntervalFormatter.oneDecimal(1.96) == "2")
    }
}
