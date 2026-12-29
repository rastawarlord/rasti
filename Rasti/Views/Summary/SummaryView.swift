//
//  SummaryView.swift
//  Rasti
//
//  Today's activity, retention, and the due forecast for every deck.
//  Read-only: it fetches ReviewLog and Deck rows and writes nothing.
//

import SwiftData
import SwiftUI

struct SummaryView: View {
    @Query(sort: \Deck.sortOrder) private var decks: [Deck]
    @Query private var logs: [ReviewLog]
    @Query private var preferences: [UserPreferences]

    private var dayStartHour: Int {
        UserPreferences.canonical(among: preferences)?.dayStartHour ?? 4
    }

    private var todayLogs: [ReviewLog] {
        let start = DeckStats.dayStart(for: .now, dayStartHour: dayStartHour)
        return logs.filter { $0.reviewedAt >= start }
    }

    /// Share of review-phase answers (not new or learning) that were Good or Easy.
    private var retention: Double? {
        let reviews = logs.filter(\.countsTowardRetention)
        guard !reviews.isEmpty else { return nil }
        let recalled = reviews.filter { $0.rating.isSuccessfulRecall }.count
        return Double(recalled) / Double(reviews.count)
    }

    private var totalDue: DeckCounts {
        decks.reduce(into: DeckCounts()) { total, deck in
            let c = DeckStats.counts(for: deck)
            total.new += c.new
            total.learning += c.learning
            total.due += c.due
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    StudyChartsView(logs: logs, decks: decks, dayStartHour: dayStartHour)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }

                FoldSection(title: "Today") {
                    LabeledContent("Cards reviewed", value: "\(todayLogs.count)")
                    LabeledContent("Retention (all time)") {
                        Text(retention.map { "\(Int(($0 * 100).rounded()))%" } ?? "—")
                    }
                }

                FoldSection(title: "Waiting now") {
                    LabeledContent("New", value: "\(totalDue.new)")
                    LabeledContent("Learning", value: "\(totalDue.learning)")
                    LabeledContent("Due for review", value: "\(totalDue.due)")
                }

                FoldSection(title: "By deck") {
                    if decks.isEmpty {
                        Text("No decks yet.").foregroundStyle(.secondary)
                    }
                    ForEach(decks.filter { !$0.isArchived }) { deck in
                        let c = DeckStats.counts(for: deck)
                        LabeledContent(deck.name) {
                            Text("\(c.new) new · \(c.learning) learning · \(c.due) due")
                                .font(.footnote.monospacedDigit())
                        }
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .appPageBackground()
        }
    }
}
