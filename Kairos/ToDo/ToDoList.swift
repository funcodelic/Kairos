//
//  ToDoList.swift
//  Kairos
//
//  The day's To Do list. There is only one in the app — always get it through
//  `getInstance(in:)`, like UserProfile. It owns ToDoListGoals (one section per
//  goal), which own ToDoListItems (one per TaskItem on the list).
//

import SwiftUI
import SwiftData

// Whether the clipboard button is on and the to-do list is showing: task rows offer
// their Add button only then. An observable object rather than a plain environment
// value, because screens already pushed onto the navigation stack keep the
// environment they were pushed with; they do see this object change.
@Observable
final class ToDoMode {
    var isOn = false
}

@Model
final class ToDoList {
    var creationDate: Date

    @Relationship(deleteRule: .cascade, inverse: \ToDoListGoal.list)
    var goals: [ToDoListGoal] = []

    init(creationDate: Date = .now) {
        self.creationDate = creationDate
    }

    // The singleton accessor: returns the one stored list, creating it the first
    // time. (If duplicates ever appear, the oldest wins.)
    static func getInstance(in context: ModelContext) -> ToDoList {
        var descriptor = FetchDescriptor<ToDoList>(sortBy: [SortDescriptor(\.creationDate)])
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let list = ToDoList()
        context.insert(list)
        try? context.save()
        return list
    }

    // Sections worth showing, in goal-priority order. Sections left empty (e.g. by
    // the cascade when a TaskItem is deleted) or orphaned from their goal are hidden.
    var orderedGoals: [ToDoListGoal] {
        goals
            .filter { $0.goal != nil && !$0.items.isEmpty }
            .sorted { ($0.goal?.priority ?? 0) < ($1.goal?.priority ?? 0) }
    }

    // Time worked across the sections on show: the day's total.
    var secondsWorked: Int {
        orderedGoals.reduce(0) { $0 + $1.secondsWorked }
    }

    func contains(_ task: TaskItem) -> Bool {
        !task.toDoListItems.isEmpty
    }

    // Puts the task on the list under its goal's section, creating the section the
    // first time that goal appears. A task already on the list is ignored.
    func add(_ task: TaskItem, in context: ModelContext) {
        guard !contains(task), let goal = task.step?.milestone?.goal else { return }
        let section: ToDoListGoal
        if let existing = goals.first(where: { $0.goal === goal }) {
            section = existing
        } else {
            section = ToDoListGoal(goal: goal)
            context.insert(section)
            section.list = self
        }
        let item = ToDoListItem(taskItemOrder: section.items.count)
        context.insert(item)
        // Linked from the task's side, so views watching the task (its row's Add
        // button) are told. Setting item.taskItem alone doesn't notify them.
        task.toDoListItems.append(item)
        item.section = section
        try? context.save()
    }

    func remove(_ item: ToDoListItem, in context: ModelContext) {
        let section = item.section
        unlink(item)
        context.delete(item)
        if let section, section.items.allSatisfy({ $0 === item }) {
            context.delete(section)
        }
        try? context.save()
    }

    // Takes the item off its task from the task's side, so the task's row is told
    // and offers Add again.
    private func unlink(_ item: ToDoListItem) {
        item.taskItem?.toDoListItems.removeAll { $0 === item }
    }

    // Starts the day over: every item and section goes. The TaskItems are untouched.
    func reset(in context: ModelContext) {
        for section in goals {
            section.items.forEach(unlink)
            context.delete(section)
        }
        try? context.save()
    }
}
