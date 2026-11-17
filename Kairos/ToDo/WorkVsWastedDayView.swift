//
//  WorkVsWastedDayView.swift
//  Kairos
//
//  The day as one bar: 16 hours, from 8 AM to midnight. Time worked (the to-do
//  list's total for today) fills in blue from the left. Time wasted (what has gone
//  by since 8 AM without being worked) fills in black from the right. The gray
//  between them is the day still open; the two meet at midnight.
//

import SwiftUI

struct WorkVsWastedDayView: View {
    // Today's time worked, rolled up from the to-do list's items.
    let secondsWorked: Int

    static let startHour = 8
    static let daySeconds = 16 * 3600

    // The blue from the Numbers palette.
    static let workedBlue = Color(red: 0, green: 162 / 255, blue: 1)

    // The same bar height as the goal header's RaceWithTimeView.
    private let barHeight: CGFloat = 10

    // Seconds gone since 8 AM today, capped at the 16-hour day. 0 before 8 AM.
    static func secondsElapsed(at now: Date) -> Int {
        let calendar = Calendar.current
        guard let start = calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: now) else { return 0 }
        return min(max(Int(now.timeIntervalSince(start)), 0), daySeconds)
    }

    // Elapsed time that wasn't worked.
    static func secondsWasted(at now: Date, secondsWorked: Int) -> Int {
        max(secondsElapsed(at: now) - secondsWorked, 0)
    }

    var body: some View {
        // Wasted time moves with the clock, so redraw on a steady tick.
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let wasted = Self.secondsWasted(at: timeline.date, secondsWorked: secondsWorked)

            // Labels at the ends, the bar between them taking all the width left,
            // and each time above its own end of the bar.
            HStack(alignment: .bottom, spacing: 8) {
                Text("Worked")
                    .foregroundStyle(Self.workedBlue)
                    .alignmentGuide(.bottom) { $0[VerticalAlignment.center] + barHeight / 2 }

                VStack(spacing: 4) {
                    HStack {
                        Text(WorkedTime.compact(secondsWorked))
                            .foregroundStyle(Self.workedBlue)
                        Spacer()
                        Text(WorkedTime.compact(wasted))
                            .foregroundStyle(.secondary)
                    }
                    bar(worked: fraction(secondsWorked), wasted: fraction(wasted))
                }

                Text("Wasted")
                    .foregroundStyle(.secondary)
                    .alignmentGuide(.bottom) { $0[VerticalAlignment.center] + barHeight / 2 }
            }
            .font(.callout)
            .monospacedDigit()
        }
    }

    private func fraction(_ seconds: Int) -> Double {
        min(Double(seconds) / Double(Self.daySeconds), 1)
    }

    // A dark gray capsule track with a light outline (so the black shows against a
    // dark window): blue from the left, black from the right.
    private func bar(worked: Double, wasted: Double) -> some View {
        GeometryReader { geo in
            ZStack {
                Capsule()
                    .fill(Color(white: 0.27))
                Capsule()
                    .fill(.black)
                    .frame(width: geo.size.width * wasted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Capsule()
                    .fill(Self.workedBlue)
                    .frame(width: geo.size.width * worked)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.6), lineWidth: 1))
        }
        .frame(height: barHeight)
    }
}

#Preview {
    WorkVsWastedDayView(secondsWorked: 2 * 3600 + 30 * 60)
        .frame(width: 300)
        .padding()
        .background(.black)
}
