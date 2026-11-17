//
//  ToDoListGoal.swift
//  Kairos
//
//  The wrapper around a Goal for a section of the to-do list. Shown in
//  ToDoListView as a ToDoListSectionHeader. The first task added from a goal
//  creates its section; later tasks from that goal join it.
//

import Foundation
import SwiftData

@Model
final class ToDoListGoal {
    var goal: Goal?   // inverse → Goal.toDoListGoals
    var list: ToDoList?   // inverse → ToDoList.goals

    @Relationship(deleteRule: .cascade, inverse: \ToDoListItem.section)
    var items: [ToDoListItem] = []

    init(goal: Goal) {
        self.goal = goal
    }

    // The shared title of its items' goal.
    var goalTitle: String {
        guard let title = goal?.title, !title.isEmpty else { return "Untitled" }
        return title
    }

    var orderedItems: [ToDoListItem] {
        items.sorted { $0.taskItemOrder < $1.taskItemOrder }
    }

    // Time worked across its items.
    var secondsWorked: Int {
        items.reduce(0) { $0 + $1.secondsWorked }
    }

    // Are all its items complete?
    var isComplete: Bool {
        !items.isEmpty && items.allSatisfy(\.isDone)
    }
}
