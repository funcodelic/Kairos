//
//  ToDoList+PrettyPrint.swift
//  Kairos
//
//  The To Do list as text for the productivity coach: what Troy intends to do
//  today and how far he has got, in the fewest lines that let the coach hold him
//  to it. Not a dump of every field. Frozen into the message when it is sent.
//

import Foundation

extension ToDoListItem {
    // One line: the task's id, whether it is done, its description, today's time.
    // Example:
    //   [3F2A9C1B] status: incomplete | Write the cover letter | 25m worked today
    func prettyPrint() -> String {
        guard let task = taskItem else { return "" }
        // The id is shortened to its first 8 characters: enough to tell a day's
        // tasks apart, and far fewer tokens than the whole UUID on every line.
        let tag = task.id.uuidString.prefix(8)
        let name = task.detail.isEmpty ? "Untitled task" : task.detail
        let worked = secondsWorked > 0 ? WorkedTime.compact(secondsWorked) : "0m"
        return "[\(tag)] status: \(isDone ? "complete" : "incomplete") | \(name) | \(worked) worked today"
    }
}

extension ToDoListGoal {
    // The goal as a heading (with its due date, if it has one), then a Tasks: line
    // with its items under it.
    func prettyPrint() -> String {
        var heading = "Goal: \(goalTitle)"
        if let due = goal?.dueDate {
            heading += " (due \(due.formatted(date: .abbreviated, time: .omitted)))"
        }
        let lines = orderedItems.map { $0.prettyPrint() }.filter { !$0.isEmpty }
        return ([heading, "  Tasks:"] + lines.map { "    " + $0 }).joined(separator: "\n")
    }
}

extension ToDoList {
    // Whether there is anything on the list to share.
    var isEmptyToShare: Bool { orderedGoals.isEmpty }

    // The whole list: a summary line, then each goal's section in priority order.
    func prettyPrint() -> String {
        let items = orderedGoals.flatMap(\.items)
        guard !items.isEmpty else { return "My To Do list for today is empty." }
        let done = items.filter(\.isDone).count
        let summary = "To Do list for today: \(done) of \(items.count) done, "
            + "\(WorkedTime.compact(secondsWorked)) worked so far today."
        return ([summary] + orderedGoals.map { $0.prettyPrint() }).joined(separator: "\n\n")
    }
}
