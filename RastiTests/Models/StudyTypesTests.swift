//
//  StudyTypesTests.swift
//  RastiTests
//

import Foundation
import Testing
@testable import Rasti

@Suite("Value types")
struct StudyTypesTests {
    @Test("CardTemplate raw values round-trip", arguments: [
        CardTemplate.forward, .reverse, .cloze(1), .cloze(42),
    ])
    func templateRoundTrip(template: CardTemplate) {
        #expect(CardTemplate(rawValue: template.rawValue) == template)
    }

    @Test("CardTemplate rejects unknown raw values", arguments: ["", "c0", "c", "cx", "front", "c-1"])
    func templateRejectsGarbage(raw: String) {
        #expect(CardTemplate(rawValue: raw) == nil)
    }

    @Test("CardTemplate encodes as a compact JSON string")
    func templateJSON() throws {
        let data = try JSONEncoder().encode([CardTemplate.forward, .cloze(3)])
        #expect(String(decoding: data, as: UTF8.self) == #"["fwd","c3"]"#)
        let decoded = try JSONDecoder().decode([CardTemplate].self, from: data)
        #expect(decoded == [.forward, .cloze(3)])
    }

    @Test("CardTemplate sorts forward, reverse, then cloze ascending")
    func templateOrdering() {
        let shuffled: [CardTemplate] = [.cloze(2), .reverse, .cloze(1), .forward]
        #expect(shuffled.sorted() == [.forward, .reverse, .cloze(1), .cloze(2)])
    }

    @Test("Ratings are ordered and only Again is a failed recall")
    func ratings() {
        #expect(Rating.allCases.map(\.rawValue) == [1, 2, 3, 4])
        #expect(Rating.again < Rating.easy)
        #expect(Rating.allCases.filter { !$0.isSuccessfulRecall } == [.again])
    }

    @Test("Hex colours normalise to #RRGGBB")
    func hexNormalisation() {
        #expect(DeckTheme.normalizedHex("0a84ff") == "#0A84FF")
        #expect(DeckTheme.normalizedHex(" #fa0 ") == "#FFAA00")
        #expect(DeckTheme.normalizedHex("#12345") == nil)
        #expect(DeckTheme.normalizedHex("#GGGGGG") == nil)
    }

    @Test("Invalid theme colours fall back to the default theme")
    func invalidThemeFallsBack() {
        let theme = DeckTheme(accentHex: "nope", badgeHex: "#123456", surfaceStyle: .filled)
        #expect(theme.accentHex == DeckTheme.default.accentHex)
        #expect(theme.badgeHex == "#123456")
    }

    @Test("Scheduler settings repair invalid values without capping valid ones")
    func schedulerValidation() {
        var raw = SchedulerSettings.default
        raw.startingEase = 1.0          // below minimum ease
        raw.minimumEase = 0.5           // below 1.0
        raw.easyBonus = .nan
        raw.graduatingIntervalDays = -3
        raw.easyIntervalDays = 0.5      // below graduating interval
        raw.lapseIntervalMultiplier = 7
        raw.maximumIntervalDays = .infinity
        raw.learningStepsMinutes = [1, -5, 0, .nan, 30]
        raw.intervalModifier = 4        // large but valid: must be kept

        let s = raw.validated()
        #expect(s.minimumEase == 1.0)
        #expect(s.startingEase == 1.0)
        #expect(s.easyBonus == SchedulerSettings.default.easyBonus)
        #expect(s.graduatingIntervalDays == 1)
        #expect(s.easyIntervalDays == 1)
        #expect(s.lapseIntervalMultiplier == 1)
        #expect(s.maximumIntervalDays == SchedulerSettings.default.maximumIntervalDays)
        #expect(s.learningStepsMinutes == [1, 30])
        #expect(s.intervalModifier == 4)
    }

    @Test("Default scheduler settings are already valid")
    func defaultsAreValid() {
        #expect(SchedulerSettings.default.validated() == SchedulerSettings.default)
    }
}
