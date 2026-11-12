//
//  WeeklyProductivity.swift
//  Kairos
//
//  Created by Troy Mulder on 7/4/26.
//

import SwiftUI
import SwiftData

struct WeeklyProductivity: View {
    // All pomodoros ever recorded. This week's are filtered out below by startedAt;
    // Calendar can't run inside a #Predicate, so we filter in Swift like the
    // rest of the app does.
    @Query private var pomodoros: [Pomodoro]

    // Any day within the week being shown.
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

    // The plot is 7 daily bins running Sunday through Saturday. A day caps out at
    // the 8-hour workday; two 30-minute pomodoros fill an hour.
    private let dayCount = 7
    private let maxHours = 8.0
    private let hoursPerPomodoro = 0.5

    // The cumulative line runs on its own scale: a full 40-hour week reaches the
    // top of the plot, so it shares the bars' vertical extent but not their axis.
    private let cumulativeCapHours = 40.0

    // A Sunday-anchored calendar so the week always runs Sunday through Saturday,
    // regardless of the device locale's first weekday.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

    // Hours worked in each day bin. A completed pomodoro lands in the bin of the
    // weekday it started in, contributing half an hour, as long as it started
    // within the week that owns `date`.
    private var hoursByDay: [Double] {
        var days = Array(repeating: 0.0, count: dayCount)
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return days }
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt,
                  week.contains(startedAt) else { continue }
            let index = calendar.component(.weekday, from: startedAt) - 1
            if days.indices.contains(index) { days[index] += hoursPerPomodoro }
        }
        return days
    }

    // A running total of hours worked through each day of the week, so the last
    // entry equals totalHours. Drives the accrued-hours line.
    private var cumulativeHoursByDay: [Double] {
        var running = 0.0
        return hoursByDay.map { running += $0; return running }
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
            Text("Weekly Productivity")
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

    // Right gutter: the cumulative line's own scale, 40h / 30h / 20h / 10h / 0,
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
            let slotWidth = geo.size.width / CGFloat(dayCount)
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

                // One bar per day, centered in its slot and grown from the bottom
                // to its share of the 8-hour cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<dayCount, id: \.self) { index in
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

                // Accrued hours worked across the week, laid over the bars with
                // each data point on its day's slot center — the same centers the
                // bars use — so the line tracks the bars column for column.
                cumulativeLine(in: geo.size, slotWidth: slotWidth)
            }
        }
        .frame(height: plotHeight)
    }

    // The green accrued-hours line. Points climb toward the 40-hour cap: a point
    // at the top means a full 40-hour week has been reached.
    private func cumulativeLine(in size: CGSize, slotWidth: CGFloat) -> some View {
        Path { path in
            for index in 0..<dayCount {
                let x = slotWidth * (CGFloat(index) + 0.5)
                let fraction = min(cumulativeHoursByDay[index] / cumulativeCapHours, 1.0)
                let y = size.height * (1 - fraction)
                let point = CGPoint(x: x, y: y)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        .stroke(Color.green, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    // Which of the 7 bins holds the selected day.
    private var selectedIndex: Int { calendar.component(.weekday, from: date) - 1 }

    // Day ticks under each bar: Sun, Mon, … Sat. The selected day's is orange.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<dayCount, id: \.self) { index in
                Text(dayLabels[index])
                    .font(axisFont)
                    .foregroundStyle(highlightsDate && index == selectedIndex ? .orange : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private let dayLabels = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Pomodoro.self, configurations: config)
    for pomodoro in samplePomodoros() {
        container.mainContext.insert(pomodoro)
    }
    return WeeklyProductivity()
        .modelContainer(container)
        .frame(width: 800, height: 500)
}

// A 6-hour day, Sunday through Saturday: 12 completed pomodoros split between the
// morning and afternoon, all clear of the 5pm–9pm window the user never works.
private func samplePomodoros() -> [Pomodoro] {
    var calendar = Calendar.current
    calendar.firstWeekday = 1 // Sunday
    guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else { return [] }

    let starts: [(hour: Int, minute: Int)] = [
        (8, 0), (8, 30), (9, 0), (9, 30), (10, 0), (10, 30),
        (13, 0), (13, 30), (14, 0), (14, 30), (15, 0), (15, 30),
    ]

    var pomodoros: [Pomodoro] = []
    // Sunday (offset 0) through Saturday (offset 6).
    for dayOffset in 0..<7 {
        guard let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) else { continue }
        for start in starts {
            pomodoros.append(samplePomodoro(on: day, hour: start.hour, minute: start.minute, calendar: calendar))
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
