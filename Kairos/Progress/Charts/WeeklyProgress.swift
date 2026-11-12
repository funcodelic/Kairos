//
//  WeeklyProgress.swift
//  Kairos
//
//  One week's progress: the number of tasks completed on each day, Sunday through
//  Saturday, with a running total across the week. The progress counterpart of
//  WeeklyEffort, in the task items' tomato red where the effort chart is orange and green.
//

import SwiftUI
import SwiftData

struct WeeklyProgress: View {
    // Every task. The week's completed ones are filtered out below by
    // completionDate; Calendar can't run inside a #Predicate, so we filter in Swift.
    @Query private var tasks: [TaskItem]

    // Any day within the week being shown.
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
    // week rather than a selected day turn this off.
    var highlightsDate = true

    private var axisFont: Font { compact ? .caption : .callout }

    // The plot is 7 daily bins running Sunday through Saturday. The scales are
    // notional and fixed, not fitted to the data: a day caps out at 100 tasks, the
    // same cap the daily chart's running total uses.
    private let dayCount = 7
    private let maxTasks = 100.0

    // The cumulative line runs on its own scale: 500 tasks in the week (five
    // 100-task days) reaches the top of the plot.
    private let cumulativeCapTasks = 500.0

    // A Sunday-anchored calendar so the week always runs Sunday through Saturday,
    // regardless of the device locale's first weekday.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

    // Tasks completed in each day bin, for tasks completed within the week that
    // owns `date`.
    private var tasksByDay: [Double] {
        var days = Array(repeating: 0.0, count: dayCount)
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return days }
        for task in tasks where task.isComplete {
            guard let completedAt = task.completionDate,
                  week.contains(completedAt) else { continue }
            let index = calendar.component(.weekday, from: completedAt) - 1
            if days.indices.contains(index) { days[index] += 1 }
        }
        return days
    }

    // A running total of tasks completed through each day of the week, so the last
    // entry equals totalTasks. Drives the accrued-tasks line.
    private var cumulativeTasksByDay: [Double] {
        var running = 0.0
        return tasksByDay.map { running += $0; return running }
    }

    private var totalTasks: Int { Int(tasksByDay.reduce(0, +)) }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 20 : 24) {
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
            Text("Weekly Progress")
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

    // Right gutter: the cumulative line's own scale, 500 / 250 / 0 tasks in the
    // week, centered on the same gridlines the left axis labels.
    private var cumulativeAxis: some View {
        verticalAxis(["500", "250", "0"], color: Color.tomato, trailing: false)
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
            let slotWidth = geo.size.width / CGFloat(dayCount)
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

                // One bar per day, centered in its slot and grown from the bottom
                // to its share of the 100-task cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<dayCount, id: \.self) { index in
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

                // Accrued tasks completed across the week, laid over the bars with
                // each data point on its day's slot center.
                cumulativeLine(in: geo.size, slotWidth: slotWidth)
            }
        }
        .frame(height: plotHeight)
    }

    // The tomato accrued-tasks line. Points climb toward the 500-task cap.
    private func cumulativeLine(in size: CGSize, slotWidth: CGFloat) -> some View {
        Path { path in
            for index in 0..<dayCount {
                let x = slotWidth * (CGFloat(index) + 0.5)
                let fraction = min(cumulativeTasksByDay[index] / cumulativeCapTasks, 1.0)
                let y = size.height * (1 - fraction)
                let point = CGPoint(x: x, y: y)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        .stroke(Color.tomato, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    // Which of the 7 bins holds the selected day.
    private var selectedIndex: Int { calendar.component(.weekday, from: date) - 1 }

    // Day ticks under each bar: Sun, Mon, … Sat. The selected day's is tomato.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<dayCount, id: \.self) { index in
                Text(dayLabels[index])
                    .font(axisFont)
                    .foregroundStyle(highlightsDate && index == selectedIndex ? Color.tomato : Color.white)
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
    let container = try! ModelContainer(for: TaskItem.self, configurations: config)
    var calendar = Calendar.current
    calendar.firstWeekday = 1 // Sunday
    let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
    // A different number of tasks each day, Sunday through Saturday.
    for (dayOffset, count) in [12, 28, 20, 35, 16, 24, 8].enumerated() {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) ?? weekStart
        for i in 0..<count {
            let done = calendar.date(bySettingHour: 9 + i % 8, minute: 0, second: 0, of: day) ?? day
            container.mainContext.insert(
                TaskItem(detail: "Sample task", completionDate: done, isComplete: true))
        }
    }
    return WeeklyProgress()
        .modelContainer(container)
        .frame(width: 800, height: 500)
}
