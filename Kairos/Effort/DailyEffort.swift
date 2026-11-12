//
//  DailyEffort.swift
//  Kairos
//
//  Created by Troy Mulder on 7/4/26.
//

import SwiftUI
import SwiftData

struct DailyEffort: View {
    // All pomodoros ever recorded. Today's are filtered out below by createdAt;
    // Calendar can't run inside a #Predicate, so we filter in Swift like the
    // rest of the app does.
    @Query private var pomodoros: [Pomodoro]

    // The day being shown; any moment within it will do.
    var date: Date = .now

    // When set, replaces the standard header with this single title line, for
    // hosts (like PerformanceWinView) that caption the chart themselves.
    var title: String? = nil

    // The title line's color; nil leaves it the surrounding foreground color. Hosts
    // use it to match a border they draw around the chart.
    var titleColor: Color? = nil

    // Height of the plot area; hosts stacking several charts pass a shorter one.
    var plotHeight: CGFloat = 260

    // A smaller rendering for hosts short on room (UserPerformanceView): smaller
    // title and axis text, tighter spacing, and only every fourth hour labelled
    // (8am, 12pm, 4pm, 8pm) so the labels don't crowd on a narrow plot.
    var compact = false

    private var axisFont: Font { compact ? .caption : .callout }

    // The plot is 16 hourly bins running 8am (8) through 11pm (23). Two 30-minute
    // pomodoros fill an hour, so a bin caps out at 1 hour of work.
    private let firstHour = 8
    private let binCount = 16
    private let maxHours = 1.0
    private let hoursPerPomodoro = 0.5

    // The accrued-hours line runs on its own scale: a full 8-hour workday reaches
    // the top of the plot, so it shares the bars' vertical extent but not their axis.
    private let cumulativeCapHours = 8.0

    // Hours worked in each hour bin. A completed pomodoro lands in the bin of the
    // hour it started in, contributing half an hour.
    private var hoursByBin: [Double] {
        var bins = Array(repeating: 0.0, count: binCount)
        let calendar = Calendar.current
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt,
                  calendar.isDate(startedAt, inSameDayAs: date) else { continue }
            let index = calendar.component(.hour, from: startedAt) - firstHour
            if bins.indices.contains(index) { bins[index] += hoursPerPomodoro }
        }
        return bins
    }

    // A running total of hours worked through each hour of the day, so the last
    // entry equals totalHours. Drives the accrued-hours line.
    private var cumulativeHoursByBin: [Double] {
        var running = 0.0
        return hoursByBin.map { running += $0; return running }
    }

    private var totalHours: Double { hoursByBin.reduce(0, +) }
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
            Text("Daily Effort")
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

    // Left gutter: 1h / 30m / 0 centered on the top, middle, and bottom gridlines.
    private var yAxis: some View {
        verticalAxis(["1h", "30m", "0"], color: .orange, trailing: true)
    }

    // Right gutter: the accrued line's own scale, 8h / 4h / 0, centered on the same
    // gridlines the left axis labels (8h sits on the 1h line). A full 8-hour day
    // reaches the top.
    private var cumulativeAxis: some View {
        verticalAxis(["8h", "4h", "0"], color: .green, trailing: false)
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
            let barWidth = slotWidth * 0.5   // 80% bar, 20% spacing per slot

            ZStack(alignment: .bottom) {
                // Gridlines at 1h (top), 30m (middle), and 0 (bottom).
                VStack(spacing: 0) {
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                    Divider()
                }

                // One bar per hour bin, centered in its slot and grown from the
                // bottom to its share of the 1-hour cap.
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<binCount, id: \.self) { index in
                        let fraction = min(hoursByBin[index] / maxHours, 1.0)
                        UnevenRoundedRectangle(
                            topLeadingRadius: barWidth * 0.25,
                            topTrailingRadius: barWidth * 0.25
                        )
                        .fill(Color.orange)
                        .frame(width: barWidth, height: geo.size.height * fraction)
                        .frame(width: slotWidth, alignment: .center)
                    }
                }

                // Accrued hours worked across the day, laid over the bars with each
                // data point on its bin's slot center — the same centers the bars
                // use — so the line tracks the bars column for column.
                cumulativeLine(in: geo.size, slotWidth: slotWidth)
            }
        }
        .frame(height: plotHeight)
    }

    // The green accrued-hours line. Points climb toward the 8-hour cap: a point at
    // the top means a full 8-hour day has been reached.
    private func cumulativeLine(in size: CGSize, slotWidth: CGFloat) -> some View {
        Path { path in
            for index in 0..<binCount {
                let x = slotWidth * (CGFloat(index) + 0.5)
                let fraction = min(cumulativeHoursByBin[index] / cumulativeCapHours, 1.0)
                let y = size.height * (1 - fraction)
                let point = CGPoint(x: x, y: y)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        .stroke(Color.green, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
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
    // orange. When compact only every fourth is shown, free to run wider than its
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
                                    .foregroundStyle(isNow ? Color.orange : Color.white)
                                    .fixedSize()
                            }
                        }
                } else {
                    Text(hourLabel(for: index))
                        .foregroundStyle(isNow ? Color.orange : Color.white)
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
    let container = try! ModelContainer(for: Pomodoro.self, configurations: config)
    for pomodoro in samplePomodoros() {
        container.mainContext.insert(pomodoro)
    }
    return DailyEffort()
        .modelContainer(container)
        .frame(width: 800, height: 500)
}

// A full 8-hour workday: 16 completed pomodoros spread across today — 6 in the
// morning (8am–12pm), 6 in the afternoon (12pm–5pm), and 4 at night (9pm–midnight).
private func samplePomodoros() -> [Pomodoro] {
    let starts: [(hour: Int, minute: Int)] = [
        (8, 0), (9, 0), (9, 30), (10, 0), (11, 0), (11, 30),
        (12, 0), (13, 0), (13, 30), (14, 0), (15, 0), (16, 0),
        (21, 0), (21, 30), (22, 0), (23, 0),
    ]
    return starts.map { samplePomodoro(hour: $0.hour, minute: $0.minute) }
}

private func samplePomodoro(hour: Int, minute: Int) -> Pomodoro {
    let start = Calendar.current.date(
        bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    let pomodoro = Pomodoro()
    pomodoro.createdAt = start
    pomodoro.startedAt = start
    pomodoro.secondsWorked = Pomodoro.limitSeconds
    pomodoro.completedAt = start.addingTimeInterval(TimeInterval(Pomodoro.limitSeconds))
    return pomodoro
}
