//
//  MonthlyProgress.swift
//  Kairos
//
//  Four weeks of progress: the number of tasks completed on each of 28 days, with
//  a running total per week. The progress counterpart of MonthlyEffort, in the
//  task items' tomato red where the effort chart is orange.
//

import SwiftUI
import SwiftData

struct MonthlyProgress: View {
    // Every task. The window's completed ones are filtered out below by
    // completionDate; Calendar can't run inside a #Predicate, so we filter in Swift.
    @Query private var tasks: [TaskItem]

    // Any day within the last week of the window being shown.
    var date: Date = .now

    // When set, replaces the standard header with this single title line, for
    // hosts (like UserPerformanceView) that caption the chart themselves.
    var title: String? = nil

    // The title line's color; nil leaves it the surrounding foreground color.
    var titleColor: Color? = nil

    // Height of the plot area; hosts stacking several charts pass a shorter one.
    var plotHeight: CGFloat = 260

    // A smaller rendering for hosts short on room: smaller title and axis text,
    // tighter spacing.
    var compact = false

    // Whether `date`'s own day label is picked out in tomato. Hosts showing a whole
    // window rather than a selected day turn this off.
    var highlightsDate = true

    private var axisFont: Font { compact ? .caption : .callout }

    // The plot is the same window as MonthlyEffort: 4 weeks of 7 daily bins, this
    // week and the 3 before it, Sunday through Saturday. The scales are notional
    // and fixed, not fitted to the data: a day caps out at 100 tasks.
    private var weekCount: Int { MonthlyEffort.weekCount }
    private let daysPerWeek = 7
    private let maxTasks = 100.0

    // Each week's cumulative line runs on its own scale: 500 tasks in the week
    // reaches the top of the plot, matching the weekly chart.
    private let cumulativeCapTasks = 500.0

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

    // Tasks completed in each of the 28 day bins, for tasks completed within the
    // 4-week window.
    private var tasksByDay: [Double] {
        var days = Array(repeating: 0.0, count: binCount)
        let start = windowStart
        guard let end = calendar.date(byAdding: .day, value: binCount, to: start) else { return days }
        for task in tasks where task.isComplete {
            guard let completedAt = task.completionDate,
                  completedAt >= start, completedAt < end else { continue }
            let index = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: completedAt)).day ?? -1
            if days.indices.contains(index) { days[index] += 1 }
        }
        return days
    }

    // A running total of tasks completed through each day, reset at the start of
    // each week: one array of 7 per week. Drives the four accrued-tasks lines.
    private var cumulativeByWeek: [[Double]] {
        let counts = tasksByDay
        return (0..<weekCount).map { week in
            var running = 0.0
            return (0..<daysPerWeek).map { day in
                running += counts[week * daysPerWeek + day]
                return running
            }
        }
    }

    private var totalTasks: Int { Int(tasksByDay.reduce(0, +)) }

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
            Text("Monthly Progress")
                .font(.title).bold()
            Text("\(totalTasks) task\(totalTasks == 1 ? "" : "s") completed")
                .font(.title2)
                .foregroundStyle(Color.tomato)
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

    // Left gutter: 100 / 50 / 0 tasks in the day, centered on the gridlines.
    private var yAxis: some View {
        verticalAxis(["100", "50", "0"], color: Color.tomato, trailing: true)
    }

    // Right gutter: the cumulative lines' shared scale, 500 / 250 / 0 tasks in the
    // week, centered on the same gridlines the left axis labels.
    private var cumulativeAxis: some View {
        verticalAxis(["500", "250", "0"], color: Color.white, trailing: false)
    }

    // Labels run top to bottom, each one's center placed on its gridline: the
    // first on the top gridline, the last on the baseline, evenly spaced between.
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
                // Gridlines at 100 (top), 50 (middle), and 0 (bottom).
                VStack(spacing: 0) {
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                    Divider()
                }

                // Thin gray dividers between the four weeks.
                weekSeparators(in: geo.size)

                // One bar per day, centered in its slot and grown from the bottom
                // to its share of the 100-task cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<binCount, id: \.self) { index in
                        let fraction = min(tasksByDay[index] / maxTasks, 1.0)
                        UnevenRoundedRectangle(
                            topLeadingRadius: barWidth * 0.25,
                            topTrailingRadius: barWidth * 0.25
                        )
                        .fill(Color.tomato)
                        .frame(width: barWidth, height: geo.size.height * fraction)
                        .frame(width: slotWidth, alignment: .center)
                    }
                }

                // One accrued-tasks line per week, each laid over its own week's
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

    // The white accrued-tasks lines, one per week. Each resets at its week's Sunday
    // and climbs toward the 500-task cap.
    private func cumulativeLines(in size: CGSize, slotWidth: CGFloat) -> some View {
        let weeks = cumulativeByWeek
        return ForEach(0..<weekCount, id: \.self) { week in
            Path { path in
                for day in 0..<daysPerWeek {
                    let globalIndex = week * daysPerWeek + day
                    let x = slotWidth * (CGFloat(globalIndex) + 0.5)
                    let fraction = min(weeks[week][day] / cumulativeCapTasks, 1.0)
                    let y = size.height * (1 - fraction)
                    let point = CGPoint(x: x, y: y)
                    if day == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
    }

    // Which of the 28 bins holds the selected day. The window always ends with the
    // selected day's week, so it's always on screen.
    private var selectedIndex: Int {
        calendar.dateComponents([.day], from: windowStart, to: calendar.startOfDay(for: date)).day ?? -1
    }

    // Day ticks under each bar: single letters (S M T W T F S) repeated for each
    // week so all 28 fit. The selected day's is tomato.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<binCount, id: \.self) { index in
                Text(dayLabels[index % daysPerWeek])
                    .font(axisFont)
                    .foregroundStyle(highlightsDate && index == selectedIndex ? Color.tomato : Color.white)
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
    let container = try! ModelContainer(for: TaskItem.self, configurations: config)
    var calendar = Calendar.current
    calendar.firstWeekday = 1 // Sunday
    let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
    let windowStart = calendar.date(byAdding: .weekOfYear, value: -3, to: thisWeek) ?? thisWeek
    // A varying number of tasks on each of the 28 days.
    for dayOffset in 0..<28 {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: windowStart) ?? windowStart
        for i in 0..<(8 + (dayOffset * 7) % 30) {
            let done = calendar.date(bySettingHour: 9 + i % 8, minute: 0, second: 0, of: day) ?? day
            container.mainContext.insert(
                TaskItem(detail: "Sample task", completionDate: done, isComplete: true))
        }
    }
    return MonthlyProgress()
        .modelContainer(container)
        .frame(width: 1000, height: 500)
}
