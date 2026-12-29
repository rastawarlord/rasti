//
//  StudyChartsView.swift
//  Rasti
//
//  Visual progress on the Summary tab: streak, right vs wrong, reviews per day,
//  time of day, study time per day and per deck, and accuracy per deck with the
//  weakest decks highlighted. Read-only. Uses Swift Charts (part of the SDK).
//
//  Layout rules (checked on iPhone and iPad widths):
//  - Each chart sits in a card tinted from the app colour, not plain white.
//  - Date labels are every 4 days in M/d form, so they never overlap.
//  - Study time uses whole minutes, or seconds when the total is under a minute.
//  - Deck rows are SwiftUI rows, so long deck names wrap instead of running off.
//

import Charts
import SwiftUI

struct StudyChartsView: View {
    let logs: [ReviewLog]
    let decks: [Deck]
    let dayStartHour: Int

    @AppStorage(AppTint.storageKey) private var appTintRaw = AppTint.launchTint.rawValue
    @Environment(\.colorScheme) private var colorScheme

    private var tint: AppTint { AppTint(rawValue: appTintRaw) ?? .standard }

    private var cardFill: Color {
        (tint.accent(for: colorScheme) ?? .accentColor).opacity(colorScheme == .dark ? 0.16 : 0.10)
    }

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

    private var dailyUnit: StudyUnit {
        StudyUnit(maxSeconds: daily.map(\.studySeconds).max() ?? 0)
    }

    private var deckUnit: StudyUnit {
        StudyUnit(maxSeconds: accuracy.map(\.studySeconds).max() ?? 0)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            streakCard
            card { outcomePie }
            card { dailyReviewsChart }
            card { studyTimePerDayChart }
            card { timeOfDayChart }
            card { studyTimePerDeckRows }
            card { accuracyPerDeckRows }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Card container

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: Streak and encouragement

    private var streakCard: some View {
        card {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(streakDays)")
                    .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                Text("day streak")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            Text(encouragement)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(split.total) answers · \(formatStudy(totalStudySeconds)) studied in total")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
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
        VStack(alignment: .leading, spacing: 10) {
            chartTitle("Right vs wrong", subtitle: "Hard, Good or Easy counts as right. Again counts as wrong.")
            if split.total == 0 {
                emptyNote
            } else {
                HStack(spacing: 18) {
                    Chart {
                        SectorMark(angle: .value("Answers", split.right), innerRadius: .ratio(0.55), angularInset: 1.5)
                            .foregroundStyle(.green)
                        SectorMark(angle: .value("Answers", split.wrong), innerRadius: .ratio(0.55), angularInset: 1.5)
                            .foregroundStyle(.red)
                    }
                    .frame(width: 140, height: 140)
                    .accessibilityLabel("Right \(split.right), wrong \(split.wrong)")
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Right: \(split.right)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        Label("Wrong: \(split.wrong)", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                        Text("\(Int((Double(split.right) / Double(split.total) * 100).rounded()))% right")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    // MARK: Reviews per day

    private var dailyReviewsChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            chartTitle("Answers per day", subtitle: "Last 14 days")
            Chart(daily) { entry in
                BarMark(x: .value("Day", entry.day, unit: .day), y: .value("Answers", entry.reviews))
                    .foregroundStyle(.blue.gradient)
                    .cornerRadius(3)
            }
            .chartXScale(range: .plotDimension(padding: 12))
            .chartXAxis { dateAxis }
            .chartYAxis { countAxis }
            .frame(height: 160)
            .accessibilityLabel("Answers per day, last 14 days")
        }
    }

    // MARK: Study time per day

    private var studyTimePerDayChart: some View {
        let unit = dailyUnit
        return VStack(alignment: .leading, spacing: 10) {
            chartTitle("Study time per day", subtitle: "Last 14 days, in \(unit.label) (estimate)")
            Chart(daily) { entry in
                BarMark(x: .value("Day", entry.day, unit: .day), y: .value(unit.label, entry.studySeconds / unit.divisor))
                    .foregroundStyle(.teal.gradient)
                    .cornerRadius(3)
            }
            .chartXScale(range: .plotDimension(padding: 12))
            .chartXAxis { dateAxis }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.25))
                    AxisValueLabel(format: FloatingPointFormatStyle<Double>().precision(.fractionLength(0)))
                }
            }
            .frame(height: 160)
            .accessibilityLabel("Study time per day, last 14 days, in \(unit.label)")
        }
    }

    // MARK: Time of day

    private var timeOfDayChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            chartTitle("When you study", subtitle: "Answers by hour of the day")
            Chart {
                ForEach(Array(hours.enumerated()), id: \.offset) { hour, count in
                    BarMark(x: .value("Hour", hour), y: .value("Answers", count))
                        .foregroundStyle(.orange.gradient)
                }
            }
            .chartXScale(domain: 0...23)
            .chartXAxis {
                AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                    AxisValueLabel {
                        if let h = value.as(Int.self) { Text(hourLabel(h)) }
                    }
                }
            }
            .chartYAxis { countAxis }
            .frame(height: 150)
            .accessibilityLabel("Answers by hour of the day")
        }
    }

    // MARK: Study time per deck (rows wrap long names)

    private var studyTimePerDeckRows: some View {
        let unit = deckUnit
        let sorted = accuracy.sorted { $0.studySeconds > $1.studySeconds }
        let maxSeconds = max(sorted.first?.studySeconds ?? 0, 1)
        return VStack(alignment: .leading, spacing: 10) {
            chartTitle("Study time per deck", subtitle: "In \(unit.label) (estimate)")
            if sorted.isEmpty {
                emptyNote
            } else {
                ForEach(sorted) { deck in
                    BarRow(
                        title: deck.deckName,
                        fraction: deck.studySeconds / maxSeconds,
                        color: .purple,
                        trailing: formatStudy(deck.studySeconds)
                    )
                }
            }
        }
    }

    // MARK: Accuracy per deck (weakest highlighted)

    private var accuracyPerDeckRows: some View {
        VStack(alignment: .leading, spacing: 10) {
            chartTitle("Accuracy per deck", subtitle: "Red = your weakest decks (under 80%, at least \(StudyInsights.minAnswersToRank) answers)")
            if accuracy.isEmpty {
                emptyNote
            } else {
                ForEach(accuracy) { deck in
                    BarRow(
                        title: deck.deckName,
                        fraction: deck.rate,
                        color: weakIDs.contains(deck.id) ? .red : .green,
                        trailing: "\(Int((deck.rate * 100).rounded()))% · \(deck.total)"
                    )
                }
                if !weakIDs.isEmpty {
                    Text("Weakest: " + accuracy.filter { weakIDs.contains($0.id) }.map(\.deckName).joined(separator: ", "))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Shared axes

    private var dateAxis: some AxisContent {
        AxisMarks(values: .stride(by: .day, count: 4)) { _ in
            AxisGridLine().foregroundStyle(.secondary.opacity(0.25))
            AxisValueLabel(format: Date.FormatStyle().month(.defaultDigits).day(.defaultDigits))
        }
    }

    private var countAxis: some AxisContent {
        AxisMarks(position: .leading) { _ in
            AxisGridLine().foregroundStyle(.secondary.opacity(0.25))
            AxisValueLabel()
        }
    }

    // MARK: Helpers

    private func chartTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var emptyNote: some View {
        Text("Nothing to chart yet. Study a few cards and this fills in.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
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

    /// Whole minutes, or seconds for under a minute, as a short label.
    private func formatStudy(_ seconds: Double) -> String {
        if seconds < 60 { return "\(Int(seconds.rounded())) sec" }
        return "\(Int((seconds / 60).rounded())) min"
    }
}

/// Picks the unit for a study-time chart: seconds if the largest value is under a minute, else minutes.
private struct StudyUnit {
    let divisor: Double
    let label: String

    init(maxSeconds: Double) {
        if maxSeconds < 60 {
            divisor = 1
            label = "seconds"
        } else {
            divisor = 60
            label = "minutes"
        }
    }
}

/// One deck row: the name wraps onto as many lines as it needs, then a bar with a value.
private struct BarRow: View {
    let title: String
    let fraction: Double
    let color: Color
    let trailing: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text(trailing)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.secondary.opacity(0.18))
                    Capsule()
                        .fill(color.gradient)
                        .frame(width: max(6, geo.size.width * min(max(fraction, 0), 1)))
                }
            }
            .frame(height: 10)
        }
        .accessibilityElement(children: .combine)
    }
}
