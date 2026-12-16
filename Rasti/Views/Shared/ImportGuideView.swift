//
//  ImportGuideView.swift
//  Rasti
//
//  "Which app are you importing from?" Pick an app and see its own steps,
//  the Rasti button to use, and what does not come across.
//

import SwiftUI

struct ImportGuideView: View {
    var showsDoneButton = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                ForEach(ImportSource.forDecks) { row($0) }
            } header: {
                Text("Makes a deck")
            }
            Section {
                ForEach(ImportSource.forNotes) { row($0) }
            } header: {
                Text("Makes notes")
            }
        }
        .navigationTitle("Import from another app")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ImportSource.self) { ImportSourceDetailView(source: $0) }
        .toolbar {
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .appPageBackground()
    }

    private func row(_ source: ImportSource) -> some View {
        NavigationLink(value: source) {
            Label(source.appName, systemImage: source.systemImage)
        }
    }
}

struct ImportSourceDetailView: View {
    let source: ImportSource

    var body: some View {
        List {
            Section("In Rasti") {
                Label(source.rastiPath, systemImage: source.destination == .deck ? "rectangle.stack" : "note.text")
                if !source.fileExtensions.isEmpty {
                    Text("Files: " + source.fileExtensions.map { "." + $0 }.joined(separator: ", "))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Copy and paste; no file.").foregroundStyle(.secondary)
                }
            }
            Section("Steps") {
                ForEach(Array(source.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1).").monospacedDigit().foregroundStyle(.secondary)
                        Text(step)
                    }
                }
            }
            Section("Not included") {
                ForEach(source.limits, id: \.self) { Text($0) }
            }
        }
        .navigationTitle(source.appName)
        .navigationBarTitleDisplayMode(.inline)
        .appPageBackground()
    }
}
