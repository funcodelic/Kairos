//
//  PerformanceWinView.swift
//  Kairos
//
//  Shown every time the timer is paused: the best day's chart on top and today's
//  below it, to spur beating the best. Work is measured in full, completed
//  pomodoros (half an hour each), counted on the day they started — the same rule
//  as the productivity charts and UserPerformanceView.
//

import SwiftUI
import SwiftData

struct PerformanceWinView: View {
    @Environment(\.dismiss) private var dismiss

    // All pomodoros ever recorded; bucketed by day in Swift, like the charts.
    @Query private var pomodoros: [Pomodoro]

    private let hoursPerPomodoro = 0.5
    private let calendar = Calendar.current

    private var today: Date { calendar.startOfDay(for: .now) }

    // Hours worked per day, keyed by the day's start.
    private var hoursByDay: [Date: Double] {
        var totals: [Date: Double] = [:]
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt else { continue }
            totals[calendar.startOfDay(for: startedAt), default: 0] += hoursPerPomodoro
        }
        return totals
    }

    private var todayHours: Double { hoursByDay[today] ?? 0 }

    // The best day before today: the record today chases. Nil on the first day of
    // work, which has nothing to be better than. On a tie the earliest wins. Same
    // rules as UserPerformanceView.
    private var pastBest: (start: Date, hours: Double)? {
        hoursByDay
            .filter { $0.key < today }
            .max { a, b in a.value != b.value ? a.value < b.value : a.key > b.key }
            .map { (start: $0.key, hours: $0.value) }
    }

    // Today has toppled the past best. Matching it isn't enough.
    private var isNewRecord: Bool {
        guard let pastBest else { return false }
        return todayHours > pastBest.hours
    }

    // The record on show in the top chart: the past best while it stands, otherwise
    // today (which either beat it or is the first day of work).
    private var best: (start: Date, hours: Double) {
        if let pastBest, !isNewRecord { return pastBest }
        return (start: today, hours: todayHours)
    }

    // No border while there is no past best. Blue on the best while it is still
    // there to be chased; green on both once today has beaten it.
    private var bestBorder: Color? {
        if isNewRecord { return .green }
        return pastBest == nil ? nil : .blue
    }

    // Today has matched the past best without beating it.
    private var isTie: Bool {
        guard let pastBest else { return false }
        return todayHours == pastBest.hours
    }

    // Today's border: green once it has beaten the best; on a tie, green at the top
    // fading to blue at the bottom (a little more and it goes green); otherwise none.
    private var todayBorder: AnyShapeStyle? {
        if isNewRecord { return AnyShapeStyle(Color.green) }
        if isTie {
            return AnyShapeStyle(LinearGradient(colors: [.green, .blue], startPoint: .top, endPoint: .bottom))
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading
            cards
        }
        .padding()
        .frame(width: 820)
    }

    // The best day's chart over today's, always both: today climbs from below the
    // best, to matching it, to beating it. Once beaten, today is the best day, so
    // the two charts are the same day and both turn green.
    private var cards: some View {
        VStack(alignment: .leading, spacing: 12) {
            card(title: bestTitle, titleColor: bestBorder, date: best.start, border: bestBorder.map { AnyShapeStyle($0) })
            card(title: todayTitle, titleColor: nil, date: today, border: todayBorder)
        }
    }

    private var heading: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isNewRecord ? "New Performance Record!" : "Beat Your Best")
                    .font(.title).bold()
                    .foregroundStyle(isNewRecord ? .green : .primary)
                if isNewRecord {
                    Text("\(hoursLabel(todayHours)) is your new daily max!")
                        .font(.caption)
                }
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "checkmark")
                    .font(.title2)
            }
            .buttonStyle(.borderless)
            .keyboardShortcut(.defaultAction)
        }
    }

    // One day's chart, with its border if it has one. The best day's title takes its
    // border's color; today's stays the default.
    private func card(title: String, titleColor: Color?, date: Date, border: AnyShapeStyle?) -> some View {
        DailyProductivity(date: date, title: title, titleColor: titleColor, plotHeight: 170)
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(border, lineWidth: 2.0)
                }
            }
    }

    // MARK: - Titles

    // "Best day: Friday June 1, 2026 (160d ago) - 2.5h"
    private var bestTitle: String {
        let day = best.start
        let name = "\(day.formatted(.dateTime.weekday(.wide))) \(day.formatted(.dateTime.month(.wide).day().year()))"
        let days = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        return "Best day: \(name) (\(max(days, 0))d ago) - \(hoursLabel(best.hours))"
    }

    // "Today - 2.0h"
    private var todayTitle: String { "Today - \(hoursLabel(todayHours))" }

    private func hoursLabel(_ hours: Double) -> String {
        "\(hours.formatted(.number.precision(.fractionLength(1))))h"
    }
}

// MARK: - Previews

// `bestCount` pomodoros five days ago and `todayCount` today.
@MainActor
private func winPreview(bestCount: Int, todayCount: Int) -> some View {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Pomodoro.self, configurations: config)
    let calendar = Calendar.current
    let earlier = calendar.date(byAdding: .day, value: -5, to: .now) ?? .now
    for (day, count) in [(earlier, bestCount), (Date.now, todayCount)] {
        for i in 0..<count {
            let start = calendar.date(bySettingHour: 9 + i / 2, minute: (i % 2) * 30, second: 0, of: day) ?? day
            let pomodoro = Pomodoro()
            pomodoro.createdAt = start
            pomodoro.startedAt = start
            pomodoro.secondsWorked = Pomodoro.limitSeconds
            pomodoro.completedAt = start.addingTimeInterval(TimeInterval(Pomodoro.limitSeconds))
            container.mainContext.insert(pomodoro)
        }
    }
    return PerformanceWinView()
        .modelContainer(container)
}

#Preview("Chasing the best") { winPreview(bestCount: 8, todayCount: 4) }
#Preview("New record") { winPreview(bestCount: 3, todayCount: 6) }
#Preview("Matching the best") { winPreview(bestCount: 4, todayCount: 4) }
#Preview("First day of work: no record yet") { winPreview(bestCount: 0, todayCount: 2) }
#Preview("No work yet: 0h baseline") { winPreview(bestCount: 0, todayCount: 0) }
