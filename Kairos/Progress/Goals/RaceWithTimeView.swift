//
//  RaceWithTimeView.swift
//  Kairos
//
//  A goal's schedule status at a glance: how far along the goal is, raced against
//  how much of its time has gone. The Progress bar on top is the share of the
//  goal's milestones that are complete; the Time bar below is how far today is from
//  the goal's start date to its due date. Progress is green while it is level with
//  or ahead of time, and tomato red when it has fallen behind.
//

import SwiftUI
import SwiftData

extension Goal {
    // How complete the goal is, 0 to 100, counting its milestones as equal siblings:
    // the share of them that are complete. 0 with no milestones.
    var percentageCompletionFromMilestones: Double {
        guard !milestones.isEmpty else { return 0 }
        let complete = milestones.filter(\.isComplete).count
        return Double(complete) / Double(milestones.count) * 100
    }

    // How much of the goal's time has gone, 0 to 100: where `date` falls between the
    // start date and the due date. 0 until the goal has both dates (it starts on its
    // first work), and 100 from the due date on.
    func percentageOfTimeElapsed(at date: Date = .now) -> Double {
        guard let startDate, let dueDate, dueDate > startDate else { return 0 }
        let elapsed = date.timeIntervalSince(startDate) / dueDate.timeIntervalSince(startDate)
        return min(max(elapsed, 0), 1) * 100
    }
}

struct RaceWithTimeView: View {
    let goal: Goal

    private var progress: Double { goal.percentageCompletionFromMilestones }
    private var time: Double { goal.percentageOfTimeElapsed() }

    // Ahead of (or level with) time is green; behind is tomato.
    private var progressColor: Color { progress >= time ? .green : .tomato }

    private let barHeight: CGFloat = 10

    var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text("Progress")
                bar(percent: progress, color: progressColor)
            }
            GridRow {
                Text("Time")
                bar(percent: time, color: .blue)
            }
        }
        // The same small gray type as the header's "Status:" label beside it.
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // A capsule track filled from the left to `percent` of its width.
    private func bar(percent: Double, color: Color) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.gray.opacity(0.6))
                Capsule()
                    .fill(color)
                    .frame(width: geo.size.width * percent / 100)
            }
        }
        .frame(height: barHeight)
    }
}

// MARK: - Previews

// A goal `daysIn` days into a 40-day run, with `done` of 5 milestones complete.
@MainActor
private func racePreview(done: Int, daysIn: Int) -> some View {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Goal.self, configurations: config)
    let calendar = Calendar.current
    let goal = Goal(
        title: "Learn Swift",
        dueDate: calendar.date(byAdding: .day, value: 40 - daysIn, to: .now),
        startDate: calendar.date(byAdding: .day, value: -daysIn, to: .now)
    )
    container.mainContext.insert(goal)
    for index in 0..<5 {
        let milestone = Milestone(title: "Milestone \(index + 1)")
        milestone.isComplete = index < done
        goal.milestones.append(milestone)
    }
    return RaceWithTimeView(goal: goal)
        .modelContainer(container)
        .frame(width: 460)
        .padding()
        .background(.black)
}

#Preview("Behind: 3 of 5 done, 70% of time gone") { racePreview(done: 3, daysIn: 28) }
#Preview("Ahead: 3 of 5 done, 40% of time gone") { racePreview(done: 3, daysIn: 16) }
#Preview("Not started") { racePreview(done: 0, daysIn: 0) }
