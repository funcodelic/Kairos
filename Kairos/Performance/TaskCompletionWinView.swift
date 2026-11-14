//
//  TaskCompletionWinView.swift
//  Kairos
//
//  Shown when a task is checked complete: the best day's chart on top and today's
//  below it, to spur beating the best. The results counterpart of
//  PerformanceWinView, with the same border rules; the measure is the number of
//  tasks completed, counted on the day they were completed — the same rule as the
//  progress charts.
//

import SwiftUI
import SwiftData

struct TaskCompletionWinView: View {
    @Environment(\.dismiss) private var dismiss

    // Every task; the completed ones are bucketed by day in Swift, like the charts.
    @Query private var tasks: [TaskItem]

    private let calendar = Calendar.current

    private var today: Date { calendar.startOfDay(for: .now) }

    // Tasks completed per day, keyed by the day's start.
    private var tasksByDay: [Date: Int] { TaskItem.completedByDay(tasks) }

    private var todayTasks: Int { tasksByDay[today] ?? 0 }

    // The best day before today: the record today chases. Nil when no task was
    // completed before today, which leaves nothing to be better than. On a tie the
    // earliest wins. Same rules as PerformanceWinView.
    private var pastBest: (start: Date, tasks: Int)? {
        tasksByDay
            .filter { $0.key < today }
            .max { a, b in a.value != b.value ? a.value < b.value : a.key > b.key }
            .map { (start: $0.key, tasks: $0.value) }
    }

    // Today has toppled the past best. Matching it isn't enough.
    private var isNewRecord: Bool {
        guard let pastBest else { return false }
        return todayTasks > pastBest.tasks
    }

    // The record on show in the top chart: the past best while it stands, otherwise
    // today (which either beat it or is the first day with a completed task).
    private var best: (start: Date, tasks: Int) {
        if let pastBest, !isNewRecord { return pastBest }
        return (start: today, tasks: todayTasks)
    }

    // No border while there is no past best. Blue on the best while it is still
    // there to be chased; green on both once today has beaten it.
    private var bestBorder: Color? {
        if isNewRecord { return .green }
        return pastBest == nil ? nil : .blue
    }

    // Today has matched the past best without beating it.
    private var isTie: Bool {
        guard let pastBest else { return false }
        return todayTasks == pastBest.tasks
    }

    // Today's border: green once it has beaten the best; on a tie, green at the top
    // fading to blue at the bottom (one more and it goes green); otherwise none.
    private var todayBorder: AnyShapeStyle? {
        if isNewRecord { return AnyShapeStyle(Color.green) }
        if isTie {
            return AnyShapeStyle(LinearGradient(colors: [.green, .blue], startPoint: .top, endPoint: .bottom))
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading
            cards
        }
        .padding()
        .frame(width: 820)
    }

    // The best day's chart over today's, always both: today climbs from below the
    // best, to matching it, to beating it. Once beaten, today is the best day, so
    // the two charts are the same day and both turn green.
    private var cards: some View {
        VStack(alignment: .leading, spacing: 12) {
            card(title: bestTitle, titleColor: bestBorder, date: best.start, border: bestBorder.map { AnyShapeStyle($0) })
            card(title: todayTitle, titleColor: nil, date: today, border: todayBorder)
        }
    }

    private var heading: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isNewRecord ? "New Task Record!" : "Beat Your Best")
                    .font(.title).bold()
                    .foregroundStyle(isNewRecord ? .green : .primary)
                if isNewRecord {
                    Text("\(tasksLabel(todayTasks)) is your new daily max!")
                        .font(.caption)
                }
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "checkmark")
                    .font(.title2)
            }
            .buttonStyle(.borderless)
            .keyboardShortcut(.defaultAction)
        }
    }

    // One day's chart, with its border if it has one. The best day's title takes its
    // border's color; today's stays the default.
    private func card(title: String, titleColor: Color?, date: Date, border: AnyShapeStyle?) -> some View {
        DailyProgress(date: date, title: title, titleColor: titleColor, plotHeight: 170)
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(border, lineWidth: 2.0)
                }
            }
    }

    // MARK: - Titles

    // "Best day: Friday June 1, 2026 (160d ago) - 7 tasks"
    private var bestTitle: String {
        let day = best.start
        let name = "\(day.formatted(.dateTime.weekday(.wide))) \(day.formatted(.dateTime.month(.wide).day().year()))"
        let days = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        return "Best day: \(name) (\(max(days, 0))d ago) - \(tasksLabel(best.tasks))"
    }

    // "Today - 4 tasks"
    private var todayTitle: String { "Today - \(tasksLabel(todayTasks))" }

    private func tasksLabel(_ count: Int) -> String {
        "\(count) task\(count == 1 ? "" : "s")"
    }
}

extension TaskItem {
    // Completed tasks per day, keyed by the day's start: a task counts on the day
    // of its completionDate. Shared by the win sheet and the stored daily max.
    static func completedByDay(_ tasks: [TaskItem]) -> [Date: Int] {
        let calendar = Calendar.current
        var totals: [Date: Int] = [:]
        for task in tasks where task.isComplete {
            guard let completedAt = task.completionDate else { continue }
            totals[calendar.startOfDay(for: completedAt), default: 0] += 1
        }
        return totals
    }
}

// MARK: - Previews

// `bestCount` tasks completed five days ago and `todayCount` today.
@MainActor
private func taskWinPreview(bestCount: Int, todayCount: Int) -> some View {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TaskItem.self, configurations: config)
    let calendar = Calendar.current
    let earlier = calendar.date(byAdding: .day, value: -5, to: .now) ?? .now
    for (day, count) in [(earlier, bestCount), (Date.now, todayCount)] {
        for i in 0..<count {
            let done = calendar.date(bySettingHour: 9 + i / 2, minute: (i % 2) * 30, second: 0, of: day) ?? day
            container.mainContext.insert(
                TaskItem(detail: "Sample task", completionDate: done, isComplete: true))
        }
    }
    return TaskCompletionWinView()
        .modelContainer(container)
}

#Preview("Chasing the best") { taskWinPreview(bestCount: 8, todayCount: 4) }
#Preview("New record") { taskWinPreview(bestCount: 3, todayCount: 6) }
#Preview("Matching the best") { taskWinPreview(bestCount: 4, todayCount: 4) }
#Preview("First day of tasks: no record yet") { taskWinPreview(bestCount: 0, todayCount: 2) }
#Preview("No tasks yet: 0 baseline") { taskWinPreview(bestCount: 0, todayCount: 0) }
