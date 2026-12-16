//
//  QuizletImportTests.swift
//  RastiTests
//

import Testing
@testable import Rasti

struct QuizletImportTests {
    @Test("Default Quizlet layout: tab between term and definition, new line between cards")
    func defaultLayout() {
        let text = "apple\tA red fruit\nbanana\tA long yellow fruit\n"
        let pairs = QuizletImport.parse(text)
        #expect(pairs == [
            QuizletImport.Pair(front: "apple", back: "A red fruit"),
            QuizletImport.Pair(front: "banana", back: "A long yellow fruit"),
        ])
    }

    @Test("Blank rows, rows without a tab, and rows with an empty side are skipped")
    func skipsBadRows() {
        let text = "\n\nno tab here\nterm only\t\n\tdefinition only\nok\tyes\n"
        #expect(QuizletImport.parse(text) == [QuizletImport.Pair(front: "ok", back: "yes")])
    }

    @Test("Tabs after the first stay in the definition")
    func extraTabsStayInDefinition() {
        let pairs = QuizletImport.parse("name\tcol one\tcol two")
        #expect(pairs == [QuizletImport.Pair(front: "name", back: "col one\tcol two")])
    }

    @Test("A custom row separator splits cards, and new lines inside a definition are kept")
    func customRowSeparator() {
        let text = "one\tfirst line\nsecond line###two\tsecond card"
        let pairs = QuizletImport.parse(text, rowSeparator: "###")
        #expect(pairs == [
            QuizletImport.Pair(front: "one", back: "first line\nsecond line"),
            QuizletImport.Pair(front: "two", back: "second card"),
        ])
    }

    @Test("Empty input gives no cards")
    func emptyInput() {
        #expect(QuizletImport.parse("").isEmpty)
    }
}
