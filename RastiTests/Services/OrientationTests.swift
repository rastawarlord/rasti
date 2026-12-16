//
//  OrientationTests.swift
//  RastiTests
//
//  The app must rotate: portrait and both landscape orientations, on iPhone and iPad.
//  Reads the generated Config/Info.plist, which project.yml fills in. Written, not run yet.
//

import Foundation
import Testing

struct OrientationTests {
    @Test("The app allows portrait and both landscape orientations")
    func supportsPortraitAndLandscape() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // RastiTests/Services
            .deletingLastPathComponent()   // RastiTests
            .deletingLastPathComponent()   // project root
        let data = try Data(contentsOf: root.appendingPathComponent("Config/Info.plist"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let orientations = try #require(plist["UISupportedInterfaceOrientations"] as? [String])
        #expect(orientations.contains("UIInterfaceOrientationPortrait"))
        #expect(orientations.contains("UIInterfaceOrientationLandscapeLeft"))
        #expect(orientations.contains("UIInterfaceOrientationLandscapeRight"))
    }
}
