//
//  AnkiImport.swift
//  Rasti
//
//  Reads Anki's "Notes in Plain Text" export (.txt). Each line is a card:
//  front, a tab, back. Lines before the cards start with "#" and are settings
//  from Anki, so they are skipped. After that, the same rules as Quizlet apply.
//

import Foundation

enum AnkiImport {
    static func pairs(from text: String) -> [QuizletImport.Pair] {
        var lines = text.components(separatedBy: .newlines)
        while let first = lines.first, first.hasPrefix("#") {
            lines.removeFirst()
        }
        return QuizletImport.parse(lines.joined(separator: "\n"))
    }
}
