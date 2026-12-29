//
//  StudyChartsView.swift
//  Rasti
//
//  Visual progress on the Summary tab: streak, right vs wrong, reviews per day,
//  time of day, study time per day and per deck, and accuracy per deck with the
//  weakest decks highlighted. Read-only. Uses Swift Charts (part of the SDK).
//

import Charts
import SwiftUI

struct StudyChartsView: View {
    let logs: [ReviewLog]
    let decks: [Deck]
    let dayStartHour: Int

    private var names: [UUID: String] {
        Dictionary(uniqueKeysWithValues: decks.map { ($0.id, $0.name) })
    }

    private var streakDays: Int {
        StudyInsights.streak(logs, dayStartHour: dayStartHour)
    }

    private var split: OutcomeSplit { StudyInsights.outcome(logs) }

    private var daily: [DayCount] {
        StudyInsights.daily(logs, days: 14, dayStartHour: dayStartHour)
    }

    private var hours: [Int] { StudyInsights.hourCounts(logs) }

    private var accuracy: [DeckAccuracy] {
        StudyInsights.accuracyByDeck(logs, names: names)
    }

    private var weakIDs: Set<String> { StudyInsights.weakestDeckIDs(accuracy) }

    private var totalStudySeconds: Double {
        logs.reduce(0) { $0 + StudyInsights.countedSeconds($1) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            streakHeader
            outcomePie
            dailyReviewsChart
            studyTimePerDayChart
            timeOfDayChart
            studyTimePerDeckChart
            accuracyPerDeckChart
        }
        .padding(.vertical, 6)
    }

    // MARK: Streak and encouragement

    private var streakHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(streakDays)")
                    .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                Text(streakDays == 1 ? "day streak" : "day streak")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            Text(encouragement)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("\(split.total) answers · \(formatMinutes(totalStudySeconds)) studied in total")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var encouragement: String {
        if split.total == 0 { return "Answer a few cards to start your streak." }
        if streakDays >= 7 { return "A full week in a row. Keep it going." }
        if streakDays >= 2 { return "You've studied \(streakDays) days running. Nice rhythm." }
        if streakDays == 1 { return "Good start. Come back tomorrow to build a streak." }
        return "Study today to start a new streak."
    }

    // MARK: Right vs wrong

    private var outcomePie: some View {
        VStack(alignment: .leading, spacing: 8) {
            chartTitle("Right vs wrong", subtitle: "Hard, Good or Easy counts as right. Again counts as wrong.")
            if split.total == 0 {
                emptyNote
            } else {
                HStack(spacing: 16) {
                    Chart {
                        SectorMark(angle: .value("Answers", split.right), innerRadius: .ratio(0.55), angularInset: 1.5)
                            .foregroundStyle(.green)
                        SectorMark(angle: .value("Answers", split.wrong), innerRadius: .ratio(0.55), angularInset: 1.5)
                            .foregroundStyle(.red)
                    }
                    .frame(width: 150, height: 150)
                    .accessibilityLabel("Right \(split.right), wrong \(split.wrong)")
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Right: \(split.right)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        Label("Wrong: \(split.wrong)", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                        Text("\(Int((Double(split.right) / Double(split.total) * 100).rounded()))% right")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: Reviews per day

    private var dailyReviewsChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            chartTitle("Answers per day", subtitle: "Last 14 study days")
            Chart(daily) { entry in
                BarMark(x: .value("Day", entry.day, unit: .day), y: .value("Answers", entry.reviews))
                    .foregroundStyle(.blue.gradient)
                    .cornerRadius(3)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
            .frame(height: 160)
            .accessibilityLabel("Answers per day, last 14 days")
        }
    }

    // MARK: Study time

    private var studyTimePerDayChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            chartTitle("Study time per day", subtitle: "Minutes, last 14 study days (estimate, answers capped at 2 minutes)")
            Chart(daily) { entry in
                BarMark(x: .value("Day", entry.day, unit: .day), y: .value("Minutes", entry.studySeconds / 60))
                    .foregroundStyle(.teal.gradient)
                    .cornerRadius(3)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
            .frame(height: 160)
            .accessibilityLabel("Study minutes per day, last 14 days")
        }
    }

    // MARK: Time of day

    private var timeOfDayChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            chartTitle("When you study", subtitle: "Answers by hour of the day")
            Chart {
                ForEach(Array(hours.enumerated()), id: \.offset) { hour, count in
                    BarMark(x: .value("Hour", hour), y: .value("Answers", count))
                        .foregroundStyle(.orange.gradient)
                }
            }
            .chartXScale(domain: 0...23)
            .chartXAxis { AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                AxisGridLine()
                AxisValueLabel { if let h = value.as(Int.self) { Text(hourLabel(h)) } }
            } }
            .frame(height: 150)
            .accessibilityLabel("Answers by hour of the day")
        }
    }

    // MARK: Study time per deck

    private var studyTimePerDeckChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            chartTitle("Study time per deck", subtitle: "Minutes (estimate)")
            if accuracy.isEmpty {
                emptyNote
            } else {
                Chart(accuracy) { deck in
                    BarMark(x: .value("Minutes", deck.studySeconds / 60), y: .value("Deck", deck.deckName))
                        .foregroundStyle(.purple.gradient)
                        .cornerRadius(3)
                }
                .frame(height: CGFloat(max(accuracy.count, 1)) * 34 + 20)
                .accessibilityLabel("Study minutes per deck")
            }
        }
    }

    // MARK: Accuracy per deck (weakest highlighted)

    private var accuracyPerDeckChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            chartTitle("Accuracy per deck", subtitle: "Red = your weakest decks (lowest accuracy, at least \(StudyInsights.minAnswersToRank) answers, under 80%)")
            if accuracy.isEmpty {
                emptyNote
            } else {
                Chart(accuracy) { deck in
                    BarMark(x: .value("Accuracy", deck.rate * 100), y: .value("Deck", deck.deckName))
                        .foregroundStyle(weakIDs.contains(deck.id) ? Color.red.gradient : Color.green.gradient)
                        .cornerRadius(3)
                        .annotation(position: .trailing) {
                            Text("\(Int((deck.rate * 100).rounded()))% · \(deck.total)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                }
                .chartXScale(domain: 0...100)
                .frame(height: CGFloat(max(accuracy.count, 1)) * 34 + 20)
                .accessibilityLabel("Accuracy per deck")
                if !weakIDs.isEmpty {
                    Text("Weakest: " + accuracy.filter { weakIDs.contains($0.id) }.map(\.deckName).joined(separator: ", "))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }
        }
    }

    // MARK: Helpers

    private func chartTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(subtitle).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var emptyNote: some View {
        Text("Nothing to chart yet. Study a few cards and this fills in.")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func hourLabel(_ hour: Int) -> String {
        switch hour {
        case 0: "12am"
        case 12: "12pm"
        case 23: "11pm"
        case 0..<12: "\(hour)am"
        default: "\(hour - 12)pm"
        }
    }

    private func formatMinutes(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        if minutes < 60 { return "\(minutes) min" }
        return String(format: "%.1f h", Double(minutes) / 60)
    }
}
