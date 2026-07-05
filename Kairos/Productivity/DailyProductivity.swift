//
//  DailyProductivity.swift
//  Kairos
//
//  Created by Troy Mulder on 7/4/26.
//

import SwiftUI
import SwiftData

struct DailyProductivity: View {
    // All pomodoros ever recorded. Today's are filtered out below by createdAt;
    // Calendar can't run inside a #Predicate, so we filter in Swift like the
    // rest of the app does.
    @Query private var pomodoros: [Pomodoro]

    // The plot is 16 hourly bins running 8am (8) through 11pm (23). Two 30-minute
    // pomodoros fill an hour, so a bin caps out at 1 hour of work.
    private let firstHour = 8
    private let binCount = 16
    private let maxHours = 1.0
    private let hoursPerPomodoro = 0.5
    private let plotHeight: CGFloat = 260

    // Hours worked in each hour bin. A completed pomodoro lands in the bin of the
    // hour it started in, contributing half an hour.
    private var hoursByBin: [Double] {
        var bins = Array(repeating: 0.0, count: binCount)
        let calendar = Calendar.current
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard calendar.isDateInToday(pomodoro.createdAt),
                  let startedAt = pomodoro.startedAt else { continue }
            let index = calendar.component(.hour, from: startedAt) - firstHour
            if bins.indices.contains(index) { bins[index] += hoursPerPomodoro }
        }
        return bins
    }

    private var totalHours: Double { hoursByBin.reduce(0, +) }
    private var completedCount: Int { Int((totalHours / hoursPerPomodoro).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            chart
        }
        .padding()
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Daily Productivity")
                .font(.title2).bold()
            Text("\(totalHours, specifier: "%.1f")h across \(completedCount) pomodoro\(completedCount == 1 ? "" : "s")")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
        }
    }

    // Left gutter: 0 / 30m / 1h aligned to the bottom, middle, and top gridlines.
    private var yAxis: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text("1h")
            Spacer()
            Text("30m")
            Spacer()
            Text("0")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .frame(width: 32, height: plotHeight, alignment: .trailing)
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
            }
        }
        .frame(height: plotHeight)
    }

    // Hour ticks under each bar: 8a, 9a, … 12p, 1p, … 11p.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<binCount, id: \.self) { index in
                Text(hourLabel(for: index))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func hourLabel(for binIndex: Int) -> String {
        let hour = firstHour + binIndex
        let period = hour < 12 ? "a" : "p"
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
    return DailyProductivity()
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
