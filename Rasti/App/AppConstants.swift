//
//  AppConstants.swift
//  Rasti
//
//  Identifiers that must match the Xcode project's Signing & Capabilities.
//  Keep these in one file so a bundle-ID change is a one-line edit.
//

import Foundation

enum AppConstants {
    /// Must equal the iCloud container ticked under
    /// Signing & Capabilities → iCloud → Containers.
    /// Convention: "iCloud." + bundle identifier.
    static let cloudKitContainerIdentifier = "iCloud.com.rastawarlord.rasti"

    /// File name of the on-disk SwiftData store (Application Support).
    static let storeName = "Rasti"
}
