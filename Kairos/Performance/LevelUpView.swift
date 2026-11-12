//
//  LevelUpView.swift
//  Kairos
//
//  Celebrates moving up a daily effort level. It opens on the level being left: the
//  threshold line above an up-arrow button, the level and its hours per day, in that
//  level's color. Tapping the arrow makes the climb: the line slides down below, and
//  the level, hours and color change to the next level's. Tapping it again pops up
//  what it takes to reach the level after that.
//
//  The level is set by the user's best day ever (UserPerformance.maxDailyHoursWorked),
//  so a level-up happens when a day's hours carry that maximum across a threshold.
//  The view is given the maximum before and after, and shows those real hours.
//
//  R&D: the levels, their hours and colors are hard-coded here for now.
//

import SwiftUI

// One daily effort level: its number, the hours per day it starts at, and its color.
struct EffortLevel {
    let number: Int
    let hours: Double
    let color: Color

    // Level 0 is no work at all, so the very first pomodoro earns Level 1. From
    // there, the same five bands as the Performance tab's max-hours color.
    static let daily: [EffortLevel] = [
        EffortLevel(number: 0, hours: 0, color: .gray),
        EffortLevel(number: 1, hours: 0.5, color: .tomato),
        EffortLevel(number: 2, hours: 2, color: .orange),
        EffortLevel(number: 3, hours: 4, color: .green),
        EffortLevel(number: 4, hours: 6, color: .blue),
        EffortLevel(number: 5, hours: 8, color: .purple),
    ]

    // The level a best day of `hours` puts the user in. A value on a threshold is in
    // the higher level (2h is Level 2).
    static func level(forDailyHours hours: Double) -> EffortLevel {
        daily.last { hours >= $0.hours } ?? daily[0]
    }

    // The level above this one; nil at the top.
    var next: EffortLevel? {
        Self.daily.first { $0.number == number + 1 }
    }
}

// A level-up to celebrate: the user's best day went from `fromHours` to `toHours`,
// and that crossed into a higher level.
struct LevelUp: Identifiable {
    let id = UUID()
    let fromHours: Double
    let toHours: Double

    // The level-up that raising the best day from `oldMax` to `newMax` earns, if any.
    static func crossed(from oldMax: Double, to newMax: Double) -> LevelUp? {
        let before = EffortLevel.level(forDailyHours: oldMax)
        let after = EffortLevel.level(forDailyHours: newMax)
        return after.number > before.number ? LevelUp(fromHours: oldMax, toHours: newMax) : nil
    }
}

struct LevelUpView: View {
    @Environment(\.dismiss) private var dismiss

    // The best day's hours before and after the pomodoro that earned this.
    let levelUp: LevelUp

    // False while showing the level being left; true once the arrow has been tapped.
    @State private var leveledUp = false

    // The popup saying what the next level takes, opened by tapping the arrow again
    // once the climb is done.
    @State private var showingNextLevel = false

    private var from: EffortLevel { EffortLevel.level(forDailyHours: levelUp.fromHours) }
    private var to: EffortLevel { EffortLevel.level(forDailyHours: levelUp.toHours) }

    // The level after the one reached; nil once the top level has been reached.
    private var next: EffortLevel? { to.next }

    // What the row shows now: the level being left with the old best day's hours,
    // then the level reached with the new best day's hours.
    private var level: EffortLevel { leveledUp ? to : from }
    private var hours: Double { leveledUp ? levelUp.toHours : levelUp.fromHours }

    // How far the line sits above the row before the climb, and below it after.
    private let lineOffset: CGFloat = 70

    var body: some View {
        VStack(spacing: 0) {
            heading
            Spacer()
            climb
            Spacer()
        }
        .padding()
        // The same size as the win sheet (PerformanceWinView).
        .frame(width: 820, height: 620)
    }

    // "Level Up": "Level" in the old level's color and "Up" white, then "Level"
    // white and "Up" in the new level's color.
    private var heading: some View {
        HStack(alignment: .top) {
            HStack(spacing: 8) {
                Text("Level")
                    .foregroundStyle(leveledUp ? Color.white : from.color)
                Text("Up")
                    .foregroundStyle(leveledUp ? to.color : Color.white)
            }
            .font(.title).bold()

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "checkmark")
                    .font(.title2)
            }
            .buttonStyle(.borderless)
            .keyboardShortcut(.defaultAction)
        }
    }

    // The threshold line and the row. The line starts above the row (the level is
    // still to be reached) and slides down below it on the climb.
    private var climb: some View {
        ZStack {
            Rectangle()
                .fill(Color.secondary)
                .frame(height: 2)
                .offset(y: leveledUp ? lineOffset : -lineOffset)

            HStack(alignment: .firstTextBaseline, spacing: 28) {
                // The first tap makes the climb, and the arrow settles to gray: its
                // job is done. A tap after that asks what the next level takes.
                Button {
                    if leveledUp {
                        showingNextLevel = true
                    } else {
                        withAnimation(.spring(duration: 0.7, bounce: 0.25)) { leveledUp = true }
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(leveledUp ? AnyShapeStyle(.secondary) : AnyShapeStyle(from.color))
                        .rotationEffect(.degrees(leveledUp ? 360 : 0))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showingNextLevel, arrowEdge: .bottom) { nextLevelPopup }

                Text("Level \(level.number)")
                    .font(.system(size: 56, weight: .bold))
                    .contentTransition(.numericText(value: Double(level.number)))

                Text("\(hours.formatted(.number.precision(.fractionLength(1)))) hours/day")
                    .font(.system(size: 40))
                    .contentTransition(.numericText(value: hours))
            }
            .foregroundStyle(level.color)
        }
        .padding(.horizontal, 60)
        .frame(height: lineOffset * 2 + 80)
    }

    // "Work 4 hours/day to reach Level 3.", in that level's color, with a checkmark
    // at the upper right to dismiss.
    private var nextLevelPopup: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Button { showingNextLevel = false } label: {
                Image(systemName: "checkmark")
                    .font(.title3)
            }
            .buttonStyle(.borderless)

            if let next {
                Text("Work \(next.hours.formatted(.number.precision(.fractionLength(0...1)))) hours/day to reach Level \(next.number).")
                    .foregroundStyle(next.color)
            } else {
                Text("Level \(to.number) is the top level.")
                    .foregroundStyle(to.color)
            }
        }
        .font(.title2)
        .padding()
    }
}

// MARK: - Previews

// A level-up earned by the pomodoro that brings the best day to `hours`.
private func levelUpPreview(reaching hours: Double) -> some View {
    LevelUpView(levelUp: LevelUp(fromHours: hours - 0.5, toHours: hours))
        .background(.black)
}

#Preview("Level 0 to 1: gray to tomato") { levelUpPreview(reaching: 0.5) }
#Preview("Level 1 to 2: tomato to orange") { levelUpPreview(reaching: 2) }
#Preview("Level 2 to 3: orange to green") { levelUpPreview(reaching: 4) }
#Preview("Level 3 to 4: green to blue") { levelUpPreview(reaching: 6) }
#Preview("Level 4 to 5: blue to purple") { levelUpPreview(reaching: 8) }
