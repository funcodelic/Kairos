//
//  DailyProgress.swift
//  Kairos
//
//  One day's progress: the number of tasks completed in each hour, with a running
//  total across the day. The progress counterpart of DailyEffort, laid out the
//  same way, in the task items' tomato red where the effort chart is orange and green.
//

import SwiftUI
import SwiftData

struct DailyProgress: View {
    // Every task. The day's completed ones are filtered out below by completionDate;
    // Calendar can't run inside a #Predicate, so we filter in Swift like the rest
    // of the app does.
    @Query private var tasks: [TaskItem]

    // The day being shown; any moment within it will do.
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
    // tighter spacing, and only every fourth hour labelled (8am, 12pm, 4pm, 8pm).
    var compact = false

    private var axisFont: Font { compact ? .caption : .callout }

    // The plot is 16 hourly bins running 8am (8) through 11pm (23), the same hours
    // as the effort chart. The scales are notional and fixed, not fitted to the
    // data: a bin caps out at 10 tasks.
    private let firstHour = 8
    private let binCount = 16
    private let maxTasks = 10.0

    // The accrued-tasks line runs on its own scale: 100 tasks in the day reaches the
    // top of the plot, so it shares the bars' vertical extent but not their axis.
    private let cumulativeCapTasks = 100.0

    // Tasks completed in each hour bin. A completed task lands in the bin of the
    // hour it was completed in.
    private var tasksByBin: [Double] {
        var bins = Array(repeating: 0.0, count: binCount)
        let calendar = Calendar.current
        for task in tasks where task.isComplete {
            guard let completedAt = task.completionDate,
                  calendar.isDate(completedAt, inSameDayAs: date) else { continue }
            let index = calendar.component(.hour, from: completedAt) - firstHour
            if bins.indices.contains(index) { bins[index] += 1 }
        }
        return bins
    }

    // A running total of tasks completed through each hour of the day, so the last
    // entry equals totalTasks. Drives the accrued-tasks line.
    private var cumulativeTasksByBin: [Double] {
        var running = 0.0
        return tasksByBin.map { running += $0; return running }
    }

    private var totalTasks: Int { Int(tasksByBin.reduce(0, +)) }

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
            Text("Daily Progress")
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

    // Left gutter: 10 / 5 / 0 tasks in the hour, centered on the top, middle, and
    // bottom gridlines.
    private var yAxis: some View {
        verticalAxis(["10", "5", "0"], color: Color.tomato, trailing: true)
    }

    // Right gutter: the accrued line's own scale, 100 / 50 / 0 tasks in the day,
    // centered on the same gridlines the left axis labels.
    private var cumulativeAxis: some View {
        verticalAxis(["100", "50", "0"], color: Color.tomato, trailing: false)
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
            let barWidth = slotWidth * 0.5

            ZStack(alignment: .bottom) {
                // Gridlines at 10 (top), 5 (middle), and 0 (bottom).
                VStack(spacing: 0) {
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                    Divider()
                }

                // One bar per hour bin, centered in its slot and grown from the
                // bottom to its share of the 10-task cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<binCount, id: \.self) { index in
                        let fraction = min(tasksByBin[index] / maxTasks, 1.0)
                        UnevenRoundedRectangle(
                            topLeadingRadius: barWidth * 0.25,
                            topTrailingRadius: barWidth * 0.25
                        )
                        .fill(Color.tomato)
                        .frame(width: barWidth, height: geo.size.height * fraction)
                        .frame(width: slotWidth, alignment: .center)
                    }
                }

                // Accrued tasks completed across the day, laid over the bars with
                // each data point on its bin's slot center.
                cumulativeLine(in: geo.size, slotWidth: slotWidth)
            }
        }
        .frame(height: plotHeight)
    }

    // The tomato accrued-tasks line. Points climb toward the 100-task cap.
    private func cumulativeLine(in size: CGSize, slotWidth: CGFloat) -> some View {
        Path { path in
            for index in 0..<binCount {
                let x = slotWidth * (CGFloat(index) + 0.5)
                let fraction = min(cumulativeTasksByBin[index] / cumulativeCapTasks, 1.0)
                let y = size.height * (1 - fraction)
                let point = CGPoint(x: x, y: y)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        .stroke(Color.tomato, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    // Which bin holds the current hour, when the day shown is today and the hour is
    // on the chart; nil otherwise.
    private var nowIndex: Int? {
        let calendar = Calendar.current
        guard calendar.isDateInToday(date) else { return nil }
        let index = calendar.component(.hour, from: .now) - firstHour
        return (0..<binCount).contains(index) ? index : nil
    }

    // Hour ticks under each bar: 8am, 9am, … 11pm, with the current hour's in
    // tomato. When compact only every fourth is shown, free to run wider than its
    // own slot since its neighbours are blank; the current hour's is shown as well,
    // and a regular label right beside it gives way so the two don't collide.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<binCount, id: \.self) { index in
                let isNow = index == nowIndex
                if compact {
                    let besideNow = nowIndex.map { abs($0 - index) == 1 } ?? false
                    // The blank Text keeps every slot the same width and height.
                    Text(" ")
                        .frame(maxWidth: .infinity)
                        .overlay {
                            if isNow || (index % 4 == 0 && !besideNow) {
                                Text(hourLabel(for: index))
                                    .foregroundStyle(isNow ? Color.tomato : Color.white)
                                    .fixedSize()
                            }
                        }
                } else {
                    Text(hourLabel(for: index))
                        .foregroundStyle(isNow ? Color.tomato : Color.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .font(axisFont)
    }

    private func hourLabel(for binIndex: Int) -> String {
        let hour = firstHour + binIndex
        let period = hour < 12 ? "am" : "pm"
        let twelveHour = hour % 12 == 0 ? 12 : hour % 12
        return "\(twelveHour)\(period)"
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TaskItem.self, configurations: config)
    // 28 tasks completed today: a few each hour through the morning and afternoon.
    let perHour: [(hour: Int, count: Int)] = [
        (8, 3), (9, 4), (10, 5), (11, 2), (13, 4), (14, 6), (15, 3), (16, 1),
    ]
    for (hour, count) in perHour {
        for i in 0..<count {
            let done = Calendar.current.date(bySettingHour: hour, minute: i * 5, second: 0, of: .now) ?? .now
            container.mainContext.insert(
                TaskItem(detail: "Sample task", completionDate: done, isComplete: true))
        }
    }
    return DailyProgress()
        .modelContainer(container)
        .frame(width: 800, height: 500)
}
