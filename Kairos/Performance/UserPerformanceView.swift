//
//  UserPerformanceView.swift
//  Kairos
//
//  The Performance tab, seen through one of two lenses: Effort (hours worked, from
//  completed pomodoros) or Progress (tasks completed
//  daily, steps weekly, milestones monthly). For the chosen lens it shows
//  the user's personal best day, week (Sunday through Saturday) or rolling 4-week
//  "month", picked with the Daily/Weekly/Monthly selector, with that record's chart
//  over the current one's. Computed live; nothing is persisted.
//

import SwiftUI
import SwiftData

struct UserPerformanceView: View {
    // All pomodoros ever recorded. Calendar can't run inside a #Predicate, so the
    // bucketing happens in Swift, like the effort charts.
    @Query private var pomodoros: [Pomodoro]

    // Same rule as the effort charts: each completed pomodoro is half an hour,
    // counted on the day it started.
    private let hoursPerPomodoro = 0.5

    // Sunday-anchored so a week always runs Sunday through Saturday.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

    // The Progress lens's data, a coarser grain for each longer period: completed
    // tasks by the day, steps by the week, milestones by the month.
    @Query private var tasks: [TaskItem]
    @Query private var steps: [Step]
    @Query private var milestones: [Milestone]

    // MARK: - Lens

    // The two halves of performance: how hard you worked and what you got done.
    enum Lens: String, CaseIterable {
        case effort = "Effort"
        case progress = "Progress"
    }

    @State private var lens: Lens = .effort

    // What the chosen lens counts, as dated amounts: half an hour per completed
    // pomodoro on the day it started, or one per completed task, step or milestone
    // (by period) when it was completed.
    // Everything below (bests, ties, borders) works on these, whichever lens is on.
    private var events: [(date: Date, amount: Double)] {
        switch lens {
        case .effort:
            pomodoros.compactMap { pomodoro in
                guard pomodoro.isComplete, let startedAt = pomodoro.startedAt else { return nil }
                return (date: startedAt, amount: hoursPerPomodoro)
            }
        case .progress:
            completionDates.map { (date: $0, amount: 1) }
        }
    }

    // When each of the selected period's kind of item was completed.
    private var completionDates: [Date] {
        switch period {
        case .daily: tasks.compactMap { $0.isComplete ? $0.completionDate : nil }
        case .weekly: steps.compactMap { $0.isComplete ? $0.completionDate : nil }
        case .monthly: milestones.compactMap { $0.isComplete ? $0.completionDate : nil }
        }
    }

    // What the Progress lens counts for the selected period, and its theme color.
    private var progressUnit: String {
        switch period {
        case .daily: "task"
        case .weekly: "step"
        case .monthly: "milestone"
        }
    }

    private var progressColor: Color {
        switch period {
        case .daily: .tomato
        case .weekly: .orange
        case .monthly: .blue
        }
    }

    // The lens's amount (hours or items) per bucket (a day, week or month), keyed by
    // the bucket's start. Called "hours" below for the effort lens it began as.
    private func hoursByBucket(_ component: Calendar.Component) -> [Date: Double] {
        var totals: [Date: Double] = [:]
        for event in events {
            guard let bucket = calendar.dateInterval(of: component, for: event.date)?.start else { continue }
            totals[bucket, default: 0] += event.amount
        }
        return totals
    }

    // The rolling 4-week windows: the same 4 Sunday-to-Saturday weeks the monthly
    // chart shows, slid to every position that holds some work. `start` is the
    // window's first Sunday.
    private var monthWindows: [(start: Date, hours: Double)] {
        let weekCount = MonthlyEffort.weekCount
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

        return starts.map { start in
            let hours = (0..<weekCount).reduce(0.0) { total, offset in
                let week = calendar.date(byAdding: .weekOfYear, value: offset, to: start)
                return total + (week.flatMap { weeks[$0] } ?? 0)
            }
            return (start: start, hours: hours)
        }
    }

    // MARK: - Selected period

    // Which record is on show: the best day, week or (rolling 4-week) month.
    enum Period: String, CaseIterable {
        case daily = "Daily"
        case weekly = "Weekly"
        case monthly = "Monthly"
    }

    @State private var period: Period = .daily

    private var today: Date { calendar.startOfDay(for: .now) }
    private var thisWeek: Date { calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? today }

    // Where the current day, week or 4-week window starts. The current window is the
    // one the monthly chart shows: this week and the three before it.
    private var currentStart: Date {
        switch period {
        case .daily: today
        case .weekly: thisWeek
        case .monthly:
            calendar.date(byAdding: .weekOfYear, value: -(MonthlyEffort.weekCount - 1), to: thisWeek) ?? thisWeek
        }
    }

    // Hours worked so far in the current day, week or 4-week window.
    private var currentHours: Double {
        switch period {
        case .daily: return hoursByBucket(.day)[today] ?? 0
        case .weekly: return hoursByBucket(.weekOfYear)[thisWeek] ?? 0
        case .monthly:
            let weeks = hoursByBucket(.weekOfYear)
            return weeks.filter { $0.key >= currentStart && $0.key <= thisWeek }.values.reduce(0, +)
        }
    }

    // The best past day, week or 4-week window: the record the current one chases.
    // Nil until there is work from before the current period began, since the first
    // data of its kind has nothing to be better than. (For the month that means the
    // first four weeks: an earlier window would only be a slice of the current one.)
    // On a tie the earliest wins: the record is held by whoever got there first.
    private var pastBest: (start: Date, hours: Double)? {
        let start = currentStart
        guard hoursByBucket(.day).keys.contains(where: { $0 < start }) else { return nil }
        let periods: [(start: Date, hours: Double)] = switch period {
        case .daily: hoursByBucket(.day).map { (start: $0.key, hours: $0.value) }
        case .weekly: hoursByBucket(.weekOfYear).map { (start: $0.key, hours: $0.value) }
        case .monthly: monthWindows
        }
        return periods
            .filter { $0.start < start }
            .max { a, b in a.hours != b.hours ? a.hours < b.hours : a.start > b.start }
    }

    // The current period has toppled the past best. Matching it isn't enough.
    private var isNewRecord: Bool {
        guard let pastBest else { return false }
        return currentHours > pastBest.hours
    }

    // The record on show in the top chart: the past best while it stands, otherwise
    // the current period (which either beat it or is the first of its kind).
    private var best: (start: Date, hours: Double) {
        if let pastBest, !isNewRecord { return pastBest }
        return (start: currentStart, hours: currentHours)
    }

    // No border while there is no past best. Blue on the best while it is still
    // there to be chased; green on both once the current period has beaten it.
    private var bestBorder: Color? {
        if isNewRecord { return .green }
        return pastBest == nil ? nil : .blue
    }

    // The current period has matched the past best without beating it.
    private var isTie: Bool {
        guard let pastBest else { return false }
        return currentHours == pastBest.hours
    }

    // The current period's border: green once it has beaten the best; on a tie,
    // green at the top fading to blue at the bottom (a little more and it goes
    // green); otherwise none.
    private var currentBorder: AnyShapeStyle? {
        if isNewRecord { return AnyShapeStyle(Color.green) }
        if isTie {
            return AnyShapeStyle(LinearGradient(colors: [.green, .blue], startPoint: .top, endPoint: .bottom))
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SegmentedTabs(options: Lens.allCases, selection: $lens) { $0.rawValue }

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                SegmentedTabs(options: Period.allCases, selection: $period) { $0.rawValue }
                // One Text, so the number is typeset on the label's line with a
                // normal word space, not set apart by the stack's spacing.
                Text("\(maxCaption) \(Text(maxNumber).foregroundStyle(maxColor))")
                    .bold()
                    .foregroundStyle(.primary)
            }

            // The record's chart over the current period's: the current one climbs
            // from below the best, to matching it, to beating it. Once beaten, the
            // current period is the best, so the two charts match and both turn green.
            VStack(alignment: .leading, spacing: 8) {
                card(title: "\(bestTitle) - \(amountLabel(best.hours))", start: best.start,
                     isCurrent: false, titleColor: bestBorder, border: bestBorder.map { AnyShapeStyle($0) })
                card(title: "\(currentTitle) - \(amountLabel(currentHours))", start: currentStart,
                     isCurrent: true, titleColor: nil, border: currentBorder)
            }
            .frame(maxWidth: 640)
        }
        .foregroundStyle(.white)
        .font(.title2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // One period's chart, compact, with its border if it has one. The best's title
    // takes its border's color (white, blue or green) to say why the border is there;
    // the current period's title stays white.
    private func card(title: String, start: Date, isCurrent: Bool, titleColor: Color?,
                      border: AnyShapeStyle?) -> some View {
        chart(title: title, titleColor: titleColor, start: start, isCurrent: isCurrent)
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(border, lineWidth: 2.0)
                }
            }
    }

    private let plotHeight: CGFloat = 110

    // The chosen lens's chart for the selected period, starting at `start`. Only the
    // current period's chart picks out today's label.
    @ViewBuilder
    private func chart(title: String, titleColor: Color?, start: Date, isCurrent: Bool) -> some View {
        // The weekly chart takes any day in its week; the monthly one a day in its
        // window's last week.
        let lastWeek = calendar.date(byAdding: .weekOfYear, value: MonthlyEffort.weekCount - 1,
                                     to: start) ?? start
        let weekDate: Date = isCurrent ? .now : start
        let monthDate: Date = isCurrent ? .now : lastWeek

        switch (lens, period) {
        case (.effort, .daily):
            DailyEffort(date: start, title: title, titleColor: titleColor, plotHeight: plotHeight, compact: true)
        case (.effort, .weekly):
            WeeklyEffort(date: weekDate, title: title, titleColor: titleColor, plotHeight: plotHeight,
                         compact: true, highlightsDate: isCurrent)
        case (.effort, .monthly):
            MonthlyEffort(date: monthDate, title: title, titleColor: titleColor, plotHeight: plotHeight,
                          compact: true, highlightsDate: isCurrent)
        case (.progress, .daily):
            DailyProgress(date: start, title: title, titleColor: titleColor, plotHeight: plotHeight, compact: true)
        case (.progress, .weekly):
            WeeklyProgress(date: weekDate, title: title, titleColor: titleColor, plotHeight: plotHeight,
                           compact: true, highlightsDate: isCurrent)
        case (.progress, .monthly):
            MonthlyProgress(date: monthDate, title: title, titleColor: titleColor, plotHeight: plotHeight,
                            compact: true, highlightsDate: isCurrent)
        }
    }

    // MARK: - Labels

    private static let dateFormat = Date.FormatStyle.dateTime
        .weekday(.abbreviated).month(.abbreviated).day().year()

    // "1h", "2.5h"
    private func hoursLabel(_ hours: Double) -> String {
        "\(hours.formatted(.number.precision(.fractionLength(0...1))))h"
    }

    // The amount as the chart captions give it: "2.5h" of effort, or "28 tasks",
    // "1 step" and the like of progress.
    private func amountLabel(_ amount: Double) -> String {
        switch lens {
        case .effort: return hoursLabel(amount)
        case .progress:
            let count = Int(amount)
            return "\(count) \(progressUnit)\(count == 1 ? "" : "s")"
        }
    }

    // The header line: "max hours worked: 1h" or "max steps completed: 8 steps".
    private var maxCaption: String {
        switch lens {
        case .effort: "max hours worked:"
        case .progress: "max \(progressUnit)s completed:"
        }
    }

    // "1h", or "0 tasks" / "1 task" / "2 tasks".
    private var maxNumber: String { amountLabel(best.hours) }

    // "Best day: Sat, Oct 31, 2026 (9 days ago)",
    // "Best week: Sun, Oct 25 – Sat, Oct 31, 2026 (2 weeks ago)",
    // "Best month: Sun, Oct 4 – Sat, Oct 31, 2026 (0 weeks ago)".
    private var bestTitle: String {
        switch period {
        case .daily:
            let days = calendar.dateComponents([.day], from: best.start, to: today).day ?? 0
            return "Best day: \(best.start.formatted(Self.dateFormat)) \(ago(days, "day"))"
        case .weekly:
            return "Best week: \(rangeLabel(from: best.start, weeks: 1))"
        case .monthly:
            return "Best month: \(rangeLabel(from: best.start, weeks: MonthlyEffort.weekCount))"
        }
    }

    private var currentTitle: String {
        switch period {
        case .daily: "Today"
        case .weekly: "This week"
        case .monthly: "This month"
        }
    }

    // A Sunday-through-Saturday range spanning `weeks` weeks, with how many weeks ago
    // its last week was.
    private func rangeLabel(from start: Date, weeks: Int) -> String {
        let lastWeek = calendar.date(byAdding: .weekOfYear, value: weeks - 1, to: start) ?? start
        let saturday = calendar.date(byAdding: .day, value: 6, to: lastWeek) ?? lastWeek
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

    // Each scale is four break points and five colors, lowest band first. A value on
    // a break point lands in the higher band (2h is orange, not tomato).
    private func color(_ hours: Double, breaks: [Double], colors: [Color]) -> Color {
        colors[breaks.firstIndex { hours < $0 } ?? breaks.count]
    }

    // The shown best's color, for its number in the header. Progress takes its period's
    // theme color; effort is banded by how many hours the best is:
    // Day: tomato < 2h, orange 2-4, green 4-6, blue 6-8, purple 8+.
    // Week: tomato < 10h, orange 10-20, green 20-30, blue 30-40, purple 40+.
    // Month: four times the weekly breaks.
    private var maxColor: Color {
        guard lens == .effort else { return progressColor }
        let breaks: [Double] = switch period {
        case .daily: [2, 4, 6, 8]
        case .weekly: [10, 20, 30, 40]
        case .monthly: [40, 80, 120, 160]
        }
        return color(best.hours, breaks: breaks, colors: [.tomato, .orange, .green, .blue, .purple])
    }
}

// MARK: - Previews

// A preview whose best day is exactly `hours` long (two pomodoros per hour), worked
// yesterday, so one preview per color band is a single line.
@MainActor
private func previewWithBestDay(hours: Int) -> some View {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Pomodoro.self, TaskItem.self, configurations: config)
    let calendar = Calendar.current
    let day = calendar.date(byAdding: .day, value: -1, to: .now) ?? .now
    // For the Progress lens: 28 tasks completed yesterday, 9 so far today.
    for (taskDay, count) in [(day, 28), (Date.now, 9)] {
        for i in 0..<count {
            let done = calendar.date(bySettingHour: 8 + i % 9, minute: 0, second: 0, of: taskDay) ?? taskDay
            container.mainContext.insert(TaskItem(detail: "Sample task", completionDate: done, isComplete: true))
        }
    }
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
        .frame(width: 700, height: 570)
        .background(.black)
}

#Preview("Tomato: 1h (under 2)") { previewWithBestDay(hours: 1) }
#Preview("Orange: 3h (2 to 4)") { previewWithBestDay(hours: 3) }
#Preview("Green: 5h (4 to 6)") { previewWithBestDay(hours: 5) }
#Preview("Blue: 7h (6 to 8)") { previewWithBestDay(hours: 7) }
#Preview("Purple: 8h (8 or more)") { previewWithBestDay(hours: 8) }
