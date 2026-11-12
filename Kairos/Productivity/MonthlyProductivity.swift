//
//  MonthlyProductivity.swift
//  Kairos
//
//  Created by Troy Mulder on 7/4/26.
//

import SwiftUI
import SwiftData

struct MonthlyProductivity: View {
    // All pomodoros ever recorded. The 4-week window is filtered out below by
    // startedAt; Calendar can't run inside a #Predicate, so we filter in Swift
    // like the rest of the app does.
    @Query private var pomodoros: [Pomodoro]

    // Any day within the last week of the window being shown.
    var date: Date = .now

    // When set, replaces the standard header with this single title line, for
    // hosts (like UserPerformanceView) that caption the chart themselves.
    var title: String? = nil

    // The title line's color; nil leaves it the surrounding foreground color. Hosts
    // use it to match a border they draw around the chart.
    var titleColor: Color? = nil

    // Height of the plot area; hosts stacking several charts pass a shorter one.
    var plotHeight: CGFloat = 260

    // A smaller rendering for hosts short on room: smaller title and axis text,
    // tighter spacing.
    var compact = false

    // Whether `date`'s own day label is picked out in orange. Hosts showing a whole
    // period rather than a selected day turn this off.
    var highlightsDate = true

    private var axisFont: Font { compact ? .caption : .callout }

    // The plot is 4 weeks of 7 daily bins — this week and the 3 weeks before it,
    // Sunday through Saturday. A day caps out at the 8-hour workday; two 30-minute
    // pomodoros fill an hour.
    static let weekCount = 4
    private var weekCount: Int { Self.weekCount }
    private let daysPerWeek = 7
    private let maxHours = 8.0
    private let hoursPerPomodoro = 0.5

    // Each week's cumulative line runs on its own scale: a full 40-hour week
    // reaches the top of the plot, so the lines share the bars' vertical extent
    // but not their axis. This matches the weekly view's accrued-hours line.
    private let cumulativeCapHours = 40.0

    private var binCount: Int { weekCount * daysPerWeek }

    // A Sunday-anchored calendar so each week always runs Sunday through Saturday,
    // regardless of the device locale's first weekday.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

    // The Sunday that opens the window: the start of the week 3 weeks before the
    // one that owns `date`.
    private var windowStart: Date {
        let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        return calendar.date(byAdding: .weekOfYear, value: -(weekCount - 1), to: thisWeekStart) ?? thisWeekStart
    }

    // Hours worked in each of the 28 day bins. A completed pomodoro lands in the
    // bin of the day it started in, contributing half an hour, as long as it
    // started within the 4-week window.
    private var hoursByDay: [Double] {
        var days = Array(repeating: 0.0, count: binCount)
        let start = windowStart
        guard let end = calendar.date(byAdding: .day, value: binCount, to: start) else { return days }
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt,
                  startedAt >= start, startedAt < end else { continue }
            let index = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: startedAt)).day ?? -1
            if days.indices.contains(index) { days[index] += hoursPerPomodoro }
        }
        return days
    }

    // A running total of hours worked through each day, reset at the start of each
    // week — one array of 7 per week. Drives the four accrued-hours lines.
    private var cumulativeByWeek: [[Double]] {
        let hours = hoursByDay
        return (0..<weekCount).map { week in
            var running = 0.0
            return (0..<daysPerWeek).map { day in
                running += hours[week * daysPerWeek + day]
                return running
            }
        }
    }

    private var totalHours: Double { hoursByDay.reduce(0, +) }
    private var completedCount: Int { Int((totalHours / hoursPerPomodoro).rounded()) }

    // Total hours worked rendered as "8h 30m", omitting a zero hours or minutes part.
    private var workedLabel: String {
        let totalMinutes = Int((totalHours * 60).rounded())
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        switch (hours, minutes) {
        case (0, 0): return "0h"
        case (_, 0): return "\(hours)h"
        case (0, _): return "\(minutes)m"
        default: return "\(hours)h \(minutes)m"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 24) {
            if let title {
                Text(title)
                    .font(compact ? .headline : .title2).bold()
                    .foregroundStyle(titleColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.foreground))
            } else {
                header
            }
            chart
        }
        .padding(compact ? 10 : 16)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Monthly Productivity")
                .font(.title).bold()
            HStack {
                Text("\(workedLabel) worked across \(completedCount) pomodoro\(completedCount == 1 ? "" : "s")")
                    .font(.title2)
                    .foregroundStyle(.orange)
                Spacer()
                Text("\(workedLabel) worked")
                    .font(.title2)
                    .foregroundStyle(.green)
            }
        }
    }

    // MARK: - Chart

    private var chart: some View {
        HStack(alignment: .top, spacing: 8) {
            yAxis
            VStack(spacing: 6) {
                plot
                xAxis
            }
            cumulativeAxis
        }
    }

    // Left gutter: 8h / 6h / 4h / 2h / 0 centered on the gridlines and baseline.
    private var yAxis: some View {
        verticalAxis(["8h", "6h", "4h", "2h", "0"], color: .orange, trailing: true)
    }

    // Right gutter: the cumulative lines' shared scale, 40h / 30h / 20h / 10h / 0,
    // centered on the same gridlines the left axis labels (40h sits on the 8h line).
    private var cumulativeAxis: some View {
        verticalAxis(["40h", "30h", "20h", "10h", "0"], color: .green, trailing: false)
    }

    // Labels run top to bottom, each one's center placed on its gridline: the
    // first on the top gridline, the last on the baseline, evenly spaced between.
    // A Spacer-based VStack can't do this — its end labels pin to the edges and
    // drift half a line-height off the line they name.
    private func verticalAxis<S: ShapeStyle>(_ labels: [String], color: S, trailing: Bool) -> some View {
        GeometryReader { geo in
            ForEach(labels.indices, id: \.self) { index in
                let fraction = CGFloat(index) / CGFloat(labels.count - 1)
                Text(labels[index])
                    .frame(width: geo.size.width, alignment: trailing ? .trailing : .leading)
                    .position(x: geo.size.width / 2, y: geo.size.height * fraction)
            }
        }
        .font(axisFont)
        .foregroundStyle(color)
        .frame(width: 40, height: plotHeight)
    }

    private var plot: some View {
        GeometryReader { geo in
            let slotWidth = geo.size.width / CGFloat(binCount)
            let barWidth = slotWidth * 0.5 // 50% bar, 50% spacing per slot

            ZStack(alignment: .bottom) {
                // Four thin gray gridlines at the 2h, 4h, 6h, and 8h steps, evenly
                // spaced from the baseline to the top of the 8-hour cap.
                VStack(spacing: 0) {
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                }

                // Thin gray dividers between the four weeks.
                weekSeparators(in: geo.size)

                // One bar per day, centered in its slot and grown from the bottom
                // to its share of the 8-hour cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<binCount, id: \.self) { index in
                        let fraction = min(hoursByDay[index] / maxHours, 1.0)
                        UnevenRoundedRectangle(
                            topLeadingRadius: barWidth * 0.25,
                            topTrailingRadius: barWidth * 0.25
                        )
                        .fill(Color.orange)
                        .frame(width: barWidth, height: geo.size.height * fraction)
                        .frame(width: slotWidth, alignment: .center)
                    }
                }

                // One accrued-hours line per week, each laid over its own week's
                // bars with each data point on its day's slot center.
                cumulativeLines(in: geo.size, slotWidth: slotWidth)
            }
        }
        .frame(height: plotHeight)
    }

    // Vertical gray lines at each boundary between adjacent weeks.
    private func weekSeparators(in size: CGSize) -> some View {
        ForEach(1..<weekCount, id: \.self) { week in
            let x = size.width * CGFloat(week) / CGFloat(weekCount)
            Rectangle()
                .fill(Color.gray.opacity(0.4))
                .frame(width: 1)
                .position(x: x, y: size.height / 2)
        }
    }

    // The green accrued-hours lines, one per week. Each resets at its week's
    // Sunday and climbs toward the 40-hour cap: a point at the top means a full
    // 40-hour week was reached.
    private func cumulativeLines(in size: CGSize, slotWidth: CGFloat) -> some View {
        let weeks = cumulativeByWeek
        return ForEach(0..<weekCount, id: \.self) { week in
            Path { path in
                for day in 0..<daysPerWeek {
                    let globalIndex = week * daysPerWeek + day
                    let x = slotWidth * (CGFloat(globalIndex) + 0.5)
                    let fraction = min(weeks[week][day] / cumulativeCapHours, 1.0)
                    let y = size.height * (1 - fraction)
                    let point = CGPoint(x: x, y: y)
                    if day == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            .stroke(Color.green, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
    }

    // Which of the 28 bins holds the selected day. The window always ends with the
    // selected day's week, so it's always on screen.
    private var selectedIndex: Int {
        calendar.dateComponents([.day], from: windowStart, to: calendar.startOfDay(for: date)).day ?? -1
    }

    // Day ticks under each bar: single letters (S M T W T F S) repeated for each
    // week so all 28 fit — the same abbreviations the productivity table uses. The
    // selected day's is orange.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<binCount, id: \.self) { index in
                Text(dayLabels[index % daysPerWeek])
                    .font(axisFont)
                    .foregroundStyle(highlightsDate && index == selectedIndex ? .orange : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private let dayLabels = ["S", "M", "T", "W", "T", "F", "S"]
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Pomodoro.self, configurations: config)
    for pomodoro in samplePomodoros() {
        container.mainContext.insert(pomodoro)
    }
    return MonthlyProductivity()
        .modelContainer(container)
        .frame(width: 1000, height: 500)
}

// A 6-hour day, Sunday through Saturday, repeated across all four weeks: 12
// completed pomodoros split between the morning and afternoon, all clear of the
// 5pm–9pm window the user never works.
private func samplePomodoros() -> [Pomodoro] {
    var calendar = Calendar.current
    calendar.firstWeekday = 1 // Sunday
    guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start,
          let windowStart = calendar.date(byAdding: .weekOfYear, value: -3, to: thisWeekStart) else { return [] }

    let starts: [(hour: Int, minute: Int)] = [
        (8, 0), (8, 30), (9, 0), (9, 30), (10, 0), (10, 30),
        (13, 0), (13, 30), (14, 0), (14, 30), (15, 0), (15, 30),
    ]

    var pomodoros: [Pomodoro] = []
    for week in 0..<4 {
        guard let weekStart = calendar.date(byAdding: .weekOfYear, value: week, to: windowStart) else { continue }
        // Sunday (offset 0) through Saturday (offset 6).
        for dayOffset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) else { continue }
            for start in starts {
                pomodoros.append(samplePomodoro(on: day, hour: start.hour, minute: start.minute, calendar: calendar))
            }
        }
    }
    return pomodoros
}

private func samplePomodoro(on day: Date, hour: Int, minute: Int, calendar: Calendar) -> Pomodoro {
    let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    let pomodoro = Pomodoro()
    pomodoro.createdAt = start
    pomodoro.startedAt = start
    pomodoro.secondsWorked = Pomodoro.limitSeconds
    pomodoro.completedAt = start.addingTimeInterval(TimeInterval(Pomodoro.limitSeconds))
    return pomodoro
}
