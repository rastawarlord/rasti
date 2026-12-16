//
//  FoldSection.swift
//  Rasti
//
//  A form section whose heading opens and closes its rows, so long screens
//  can be shortened. Sections start closed.
//

import SwiftUI

struct FoldSection<Content: View>: View {
    let title: String
    var footer: String?
    @ViewBuilder var content: () -> Content

    @State private var isOpen = false

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $isOpen) {
                content()
            } label: {
                Text(title).font(.headline)
            }
        } footer: {
            if let footer { Text(footer) }
        }
    }
}
