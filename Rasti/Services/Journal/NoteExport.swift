//
//  NoteExport.swift
//  Rasti
//
//  Exports notes to a Markdown file or a PDF, using only Apple's frameworks.
//  Files are written to the temporary folder and shared through the share sheet.
//  Nothing leaves the phone unless the user chooses a share target.
//

import Foundation
import UIKit

enum NoteExport {
    enum Format: String, CaseIterable, Identifiable {
        case markdown = "Markdown"
        case pdf = "PDF"

        var id: String { rawValue }
        var fileExtension: String { self == .markdown ? "md" : "pdf" }
    }

    /// Writes all notes in the chosen format and returns the file URL.
    static func export(_ entries: [JournalEntry], as format: Format) throws -> URL {
        let sorted = entries.sorted { $0.createdAt < $1.createdAt }
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Rasti-notes-\(stamp).\(format.fileExtension)")
        let data: Data
        switch format {
        case .markdown: data = markdown(for: sorted).data(using: .utf8) ?? Data()
        case .pdf: data = pdf(for: sorted)
        }
        try data.write(to: url, options: .atomic)
        return url
    }

    static func markdown(for entries: [JournalEntry]) -> String {
        var out = "# Rasti notes\n"
        for entry in entries {
            let date = entry.createdAt.formatted(date: .long, time: .shortened)
            out += "\n## \(entry.title.flatMap { $0.isEmpty ? nil : $0 } ?? date)\n"
            if entry.title != nil { out += "\n*\(date)*\n" }
            if !entry.folder.isEmpty { out += "\n*Folder: \(entry.folder)*\n" }
            out += "\n\(entry.text)\n"
            if !entry.audioFileName.isEmpty {
                out += "\n*Voice note attached: \(entry.audioFileName)*\n"
            }
        }
        return out
    }

    static func pdf(for entries: [JournalEntry]) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
        let margin: CGFloat = 48
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let titleFont = UIFont.boldSystemFont(ofSize: 22)
        let headFont = UIFont.boldSystemFont(ofSize: 13)
        let bodyFont = UIFont.systemFont(ofSize: 12)
        let width = page.width - margin * 2

        return renderer.pdfData { context in
            context.beginPage()
            var y = margin

            func ensureRoom(_ height: CGFloat) {
                if y + height > page.height - margin {
                    context.beginPage()
                    y = margin
                }
            }

            func draw(_ text: String, font: UIFont, color: UIColor = .black) {
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                let box = (text as NSString).boundingRect(
                    with: CGSize(width: width, height: .greatestFiniteMagnitude),
                    options: .usesLineFragmentOrigin, attributes: attributes, context: nil)
                ensureRoom(box.height)
                (text as NSString).draw(in: CGRect(x: margin, y: y, width: width, height: box.height),
                                        withAttributes: attributes)
                y += box.height + 6
            }

            draw("Rasti notes", font: titleFont)
            y += 8
            for entry in entries {
                draw(entry.createdAt.formatted(date: .long, time: .shortened), font: headFont, color: .darkGray)
                if !entry.folder.isEmpty { draw("Folder: \(entry.folder)", font: headFont, color: .darkGray) }
                draw(entry.text, font: bodyFont)
                if !entry.audioFileName.isEmpty {
                    draw("(Voice note attached, not included in PDF)", font: bodyFont, color: .gray)
                }
                y += 12
            }
        }
    }
}
