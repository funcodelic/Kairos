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

    // Today's time worked on the task: only the fettinas started today count, so
    // work from earlier days stays out of the day's list. Sections and the list
    // add these up.
    var secondsWorked: Int {
        guard let taskItem else { return 0 }
        let calendar = Calendar.current
        return taskItem.fettinas
            .filter { calendar.isDateInToday($0.startTime) }
            .reduce(0) { $0 + $1.secondsWorked }
    }

    // Today's time worked, rounded down.
    var minutesWorked: Int { secondsWorked / 60 }
}
