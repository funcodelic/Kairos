//
//  UserPerformanceView.swift
//  Kairos
//
//  The Performance tab: the user's personal bests for hours worked in a day, a
//  week (Sunday through Saturday) and a rolling 4-week "month", each with when it
//  happened.
//  Computed live from the Pomodoro history; nothing is persisted.
//

import SwiftUI
import SwiftData

struct UserPerformanceView: View {
    // All pomodoros ever recorded. Calendar can't run inside a #Predicate, so the
    // bucketing happens in Swift, like the productivity charts.
    @Query private var pomodoros: [Pomodoro]

    // Same rule as the productivity charts: each completed pomodoro is half an hour,
    // counted on the day it started.
    private let hoursPerPomodoro = 0.5

    // Sunday-anchored so a week always runs Sunday through Saturday.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

    // Hours worked per bucket (a day, week or month), keyed by the bucket's start.
    private func hoursByBucket(_ component: Calendar.Component) -> [Date: Double] {
        var totals: [Date: Double] = [:]
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt,
                  let bucket = calendar.dateInterval(of: component, for: startedAt)?.start
            else { continue }
            totals[bucket, default: 0] += hoursPerPomodoro
        }
        return totals
    }

    // The best bucket. On a tie the earliest wins: the record is held by whoever got
    // there first, and beating it means exceeding it.
    private func best(_ component: Calendar.Component) -> (start: Date, hours: Double)? {
        hoursByBucket(component)
            .max { a, b in a.value != b.value ? a.value < b.value : a.key > b.key }
            .map { (start: $0.key, hours: $0.value) }
    }

    private var maxDay: (start: Date, hours: Double)? { best(.day) }
    private var maxWeek: (start: Date, hours: Double)? { best(.weekOfYear) }

    // The best rolling 4-week window: the same 4 Sunday-to-Saturday weeks the monthly
    // chart shows, slid to wherever the total was highest. `start` is the window's
    // first Sunday. Ties go to the earliest window, as with the other maximums.
    private var maxMonth: (start: Date, hours: Double)? {
        let weekCount = MonthlyProductivity.weekCount
        let weeks = hoursByBucket(.weekOfYear)

        // Any window containing a week with work starts 0 to weekCount-1 weeks before it.
        var starts: Set<Date> = []
        for week in weeks.keys {
            for back in 0..<weekCount {
                if let start = calendar.date(byAdding: .weekOfYear, value: -back, to: week) {
                    starts.insert(start)
                }
            }
        }

        let windows: [(start: Date, hours: Double)] = starts.map { start in
            let hours = (0..<weekCount).reduce(0.0) { total, offset in
                let week = calendar.date(byAdding: .weekOfYear, value: offset, to: start)
                return total + (week.flatMap { weeks[$0] } ?? 0)
            }
            return (start: start, hours: hours)
        }
        return windows.max { a, b in a.hours != b.hours ? a.hours < b.hours : a.start > b.start }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Maximum Hours Worked")
                .font(.headline)
                .foregroundStyle(.secondary)

            row("Daily", hours: maxDay?.hours, detail: dayLabel, color: dailyColor)
            row("Weekly", hours: maxWeek?.hours, detail: weekLabel, color: weeklyColor)
            row("Monthly", hours: maxMonth?.hours, detail: monthLabel, color: monthlyColor)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ title: String, hours: Double?, detail: String?, color: Color = .white) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(title): \((hours ?? 0).formatted(.number.precision(.fractionLength(0...1))))h")
                .foregroundStyle(color)
            if let detail {
                Text(detail)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Labels

    private static let dateFormat = Date.FormatStyle.dateTime
        .weekday(.abbreviated).month(.abbreviated).day().year()

    // "Sat, Oct 31, 2026 (9 days ago)"
    private var dayLabel: String? {
        guard let start = maxDay?.start else { return nil }
        let today = calendar.startOfDay(for: .now)
        let days = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        return "\(start.formatted(Self.dateFormat)) \(ago(days, "day"))"
    }

    // "Sun, Oct 25 – Sat, Oct 31, 2026 (2 weeks ago)": the Sunday that starts the best
    // week through its Saturday, counted back in whole Sunday-start weeks.
    private var weekLabel: String? {
        guard let start = maxWeek?.start else { return nil }
        return rangeLabel(from: start, weeks: 1)
    }

    // "Sun, Oct 4 – Sat, Oct 31, 2026 (0 weeks ago)": the best 4-week window, counted
    // back from its last week.
    private var monthLabel: String? {
        guard let start = maxMonth?.start else { return nil }
        return rangeLabel(from: start, weeks: MonthlyProductivity.weekCount)
    }

    // A Sunday-through-Saturday range spanning `weeks` weeks, with how many weeks ago
    // its last week was.
    private func rangeLabel(from start: Date, weeks: Int) -> String? {
        guard let lastWeek = calendar.date(byAdding: .weekOfYear, value: weeks - 1, to: start),
              let saturday = calendar.date(byAdding: .day, value: 6, to: lastWeek),
              let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else { return nil }
        let days = calendar.dateComponents([.day], from: lastWeek, to: thisWeek).day ?? 0
        // The year is shown once at the end, unless the range straddles New Year's.
        let sameYear = calendar.component(.year, from: start) == calendar.component(.year, from: saturday)
        let first = sameYear
            ? start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            : start.formatted(Self.dateFormat)
        return "\(first) – \(saturday.formatted(Self.dateFormat)) \(ago(days / 7, "week"))"
    }

    // "(0 days ago)", "(1 day ago)", "(2 days ago)".
    private func ago(_ count: Int, _ unit: String) -> String {
        let n = max(count, 0)
        return "(\(n) \(unit)\(n == 1 ? "" : "s") ago)"
    }

    // MARK: - Colors

    private static let tomato = Color(red: 1.0, green: 0.39, blue: 0.28)

    // Each scale is four break points and five colors, lowest band first. A value on
    // a break point lands in the higher band (2h is orange, not tomato).
    private func color(_ hours: Double, breaks: [Double], colors: [Color]) -> Color {
        colors[breaks.firstIndex { hours < $0 } ?? breaks.count]
    }

    // Day: tomato < 2h, orange 2-4, green 4-6, blue 6-8, purple 8+.
    private var dailyColor: Color {
        color(maxDay?.hours ?? 0, breaks: [2, 4, 6, 8],
              colors: [Self.tomato, .orange, .green, .blue, .purple])
    }

    // Week: tomato < 10h, orange 10-20, green 20-30, blue 30-40, purple 40+.
    private var weeklyColor: Color {
        color(maxWeek?.hours ?? 0, breaks: [10, 20, 30, 40],
              colors: [Self.tomato, .orange, .green, .blue, .purple])
    }

    // Month: four times the weekly breaks, same colors.
    private var monthlyColor: Color {
        color(maxMonth?.hours ?? 0, breaks: [40, 80, 120, 160],
              colors: [Self.tomato, .orange, .green, .blue, .purple])
    }
}

// MARK: - Previews

// A preview whose best day is exactly `hours` long (two pomodoros per hour), worked
// yesterday, so one preview per color band is a single line.
@MainActor
private func previewWithBestDay(hours: Int) -> some View {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Pomodoro.self, configurations: config)
    let calendar = Calendar.current
    let day = calendar.date(byAdding: .day, value: -1, to: .now) ?? .now
    for i in 0..<(hours * 2) {
        let start = calendar.date(bySettingHour: 6 + i / 2, minute: (i % 2) * 30, second: 0, of: day) ?? day
        let pomodoro = Pomodoro()
        pomodoro.startedAt = start
        pomodoro.secondsWorked = Pomodoro.limitSeconds
        pomodoro.completedAt = start.addingTimeInterval(TimeInterval(Pomodoro.limitSeconds))
        container.mainContext.insert(pomodoro)
    }
    return UserPerformanceView()
        .modelContainer(container)
        .padding()
        .frame(width: 500, height: 200)
        .background(.black)
}

#Preview("Tomato: 1h (under 2)") { previewWithBestDay(hours: 1) }
#Preview("Orange: 3h (2 to 4)") { previewWithBestDay(hours: 3) }
#Preview("Green: 5h (4 to 6)") { previewWithBestDay(hours: 5) }
#Preview("Blue: 7h (6 to 8)") { previewWithBestDay(hours: 7) }
#Preview("Purple: 8h (8 or more)") { previewWithBestDay(hours: 8) }
