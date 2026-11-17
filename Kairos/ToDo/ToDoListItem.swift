//
//  ToDoListItem.swift
//  Kairos
//
//  One TaskItem on the day's list. It points at the task rather than copying it,
//  so time worked still rolls up into the goal. Its completeness is its own: it
//  does not complete the TaskItem.
//

import Foundation
import SwiftData

@Model
final class ToDoListItem {
    var creationTime: Date
    var taskItemOrder: Int   // the order within its section
    var isComplete: Bool
    var estimatedTime: Int   // in minutes

    var taskItem: TaskItem?   // inverse → TaskItem.toDoListItems
    var section: ToDoListGoal?   // inverse → ToDoListGoal.items

    init(
        creationTime: Date = .now,
        taskItemOrder: Int = 0,
        isComplete: Bool = false,
        estimatedTime: Int = 0
    ) {
        self.creationTime = creationTime
        self.taskItemOrder = taskItemOrder
        self.isComplete = isComplete
        self.estimatedTime = estimatedTime
    }

    // Done if checked off here or if the task itself was completed in the goal views.
    var isDone: Bool { isComplete || taskItem?.isComplete == true }

    var taskDetail: String { taskItem?.detail ?? "" }

    // Summed from the task's fettinas, rounded down.
    var minutesWorked: Int { (taskItem?.secondsWorked ?? 0) / 60 }
}
