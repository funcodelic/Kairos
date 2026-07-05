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

    // The plot is 7 daily bins running Sunday through Saturday. A day caps out at
    // the 8-hour workday; two 30-minute pomodoros fill an hour.
    private let dayCount = 7
    private let maxHours = 8.0
    private let hoursPerPomodoro = 0.5
    private let plotHeight: CGFloat = 260

    // A Sunday-anchored calendar so the week always runs Sunday through Saturday,
    // regardless of the device locale's first weekday.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

    // Hours worked in each day bin. A completed pomodoro lands in the bin of the
    // weekday it started in, contributing half an hour, as long as it started
    // within the week that owns Date.now().
    private var hoursByDay: [Double] {
        var days = Array(repeating: 0.0, count: dayCount)
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now) else { return days }
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt,
                  week.contains(startedAt) else { continue }
            let index = calendar.component(.weekday, from: startedAt) - 1
            if days.indices.contains(index) { days[index] += hoursPerPomodoro }
        }
        return days
    }

    private var totalHours: Double { hoursByDay.reduce(0, +) }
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
            Text("Weekly Productivity")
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

    // Left gutter: 8h / 6h / 4h / 2h / 0 aligned to the gridlines and baseline.
    private var yAxis: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text("8h")
            Spacer()
            Text("6h")
            Spacer()
            Text("4h")
            Spacer()
            Text("2h")
            Spacer()
            Text("0")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .frame(width: 32, height: plotHeight, alignment: .trailing)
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
            }
        }
        .frame(height: plotHeight)
    }

    // Day ticks under each bar: Sun, Mon, … Sat.
    private var xAxis: some View {
        HStack(spacing: 0) {
            ForEach(0..<dayCount, id: \.self) { index in
                Text(dayLabels[index])
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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
