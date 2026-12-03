//
//  MonthlyProgress.swift
//  Kairos
//
//  Four weeks of progress: the number of milestones completed on each of 28 days, with
//  a running total across the whole window. The progress counterpart of MonthlyEffort, in the
//  milestones' blue.
//

import SwiftUI
import SwiftData

struct MonthlyProgress: View {
    // Every milestone. The window's completed ones are filtered out below by
    // completionDate; Calendar can't run inside a #Predicate, so we filter in Swift.
    @Query private var milestones: [Milestone]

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

    // Whether `date`'s own day label is picked out in blue. Hosts showing a whole
    // window rather than a selected day turn this off.
    var highlightsDate = true

    private var axisFont: Font { compact ? .caption : .callout }

    // The plot is the same window as MonthlyEffort: 4 weeks of 7 daily bins, this
    // week and the 3 before it, Sunday through Saturday. The scales are notional
    // and fixed, not fitted to the data: a day caps out at 2 milestones.
    private var weekCount: Int { MonthlyEffort.weekCount }
    private let daysPerWeek = 7
    private let maxMilestones = 2.0

    // The cumulative line runs on its own scale: the goal of 40 milestones in the
    // window is the top of the plot.
    private let cumulativeCapMilestones = 40.0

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

    // Milestones completed in each of the 28 day bins, for milestones completed within the
    // 4-week window.
    private var milestonesByDay: [Double] {
        var days = Array(repeating: 0.0, count: binCount)
        let start = windowStart
        guard let end = calendar.date(byAdding: .day, value: binCount, to: start) else { return days }
        for milestone in milestones where milestone.isComplete {
            guard let completedAt = milestone.completionDate,
                  completedAt >= start, completedAt < end else { continue }
            let index = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: completedAt)).day ?? -1
            if days.indices.contains(index) { days[index] += 1 }
        }
        return days
    }

    // A running total of milestones completed through each of the 28 days, so the last
    // entry equals totalMilestones. Drives the accrued-milestones line.
    private var cumulativeMilestonesByDay: [Double] {
        var running = 0.0
        return milestonesByDay.map { running += $0; return running }
    }

    private var totalMilestones: Int { Int(milestonesByDay.reduce(0, +)) }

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
            Text("Monthly Progress")
                .font(.title).bold()
            Text("\(totalMilestones) milestone\(totalMilestones == 1 ? "" : "s") completed")
                .font(.title2)
                .foregroundStyle(Color.blue)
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

    // Left gutter: 2 / 1 / 0 milestones in the day, centered on the gridlines.
    private var yAxis: some View {
        verticalAxis(["2", "1", "0"], color: Color.blue, trailing: true)
    }

    // Right gutter: the cumulative line's own scale, 40 / 20 / 0 milestones, centered on the same gridlines the left axis labels.
    private var cumulativeAxis: some View {
        verticalAxis(["40", "20", "0"], color: Color.blue, trailing: false)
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
                // Gridlines at 2 (top), 1 (middle), and 0 (bottom).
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
                // to its share of the 2-milestone cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<binCount, id: \.self) { index in
                        let fraction = min(milestonesByDay[index] / maxMilestones, 1.0)
                        UnevenRoundedRectangle(
                            topLeadingRadius: barWidth * 0.25,
                            topTrailingRadius: barWidth * 0.25
                        )
                        .fill(Color.blue)
                        .frame(width: barWidth, height: geo.size.height * fraction)
                        .frame(width: slotWidth, alignment: .center)
                    }
                }

                // Accrued milestones completed across all four weeks, laid over the bars
                // with each data point on its day's slot center.
                cumulativeLine(in: geo.size, slotWidth: slotWidth)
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

    // The blue accrued-milestones line: one line across the whole window, climbing
    // toward the 40-milestone cap.
    private func cumulativeLine(in size: CGSize, slotWidth: CGFloat) -> some View {
        Path { path in
            for index in 0..<binCount {
                let x = slotWidth * (CGFloat(index) + 0.5)
                let fraction = min(cumulativeMilestonesByDay[index] / cumulativeCapMilestones, 1.0)
                let y = size.height * (1 - fraction)
                let point = CGPoint(x: x, y: y)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        .stroke(Color.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    // Which of the 28 bins holds the selected day. The window always ends with the
    // selected day's week, so it's always on screen.
    private var selectedIndex: Int {
        calendar.dateComponents([.day], from: windowStart, to: calendar.startOfDay(for: date)).day ?? -1
    }

    // Day ticks under each bar: single letters (S M T W T F S) repeated for each
    // week so all 28 fit. The selected day's is blue.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<binCount, id: \.self) { index in
                Text(dayLabels[index % daysPerWeek])
                    .font(axisFont)
                    .foregroundStyle(highlightsDate && index == selectedIndex ? Color.blue : Color.white)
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
    let container = try! ModelContainer(for: Milestone.self, configurations: config)
    var calendar = Calendar.current
    calendar.firstWeekday = 1 // Sunday
    let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
    let windowStart = calendar.date(byAdding: .weekOfYear, value: -3, to: thisWeek) ?? thisWeek
    // A varying number of milestones on each of the 28 days.
    for dayOffset in 0..<28 {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: windowStart) ?? windowStart
        for i in 0..<((dayOffset * 7) % 3) {
            let done = calendar.date(bySettingHour: 9 + i % 8, minute: 0, second: 0, of: day) ?? day
            container.mainContext.insert(
                Milestone(title: "Sample milestone", isComplete: true, completionDate: done))
        }
    }
    return MonthlyProgress()
        .modelContainer(container)
        .frame(width: 1000, height: 500)
}
