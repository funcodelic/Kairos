//
//  TaskItem.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import Foundation
import SwiftData

@Model
final class TaskItem {
    var detail: String
    var sortOrder: Int   // hidden — persists the user's manual ordering within a Step
    var creationDate: Date
    var completionDate: Date?
    var isComplete: Bool

    var step: Step?   // inverse → Step.tasks

    // The slices of work done on this task, one per play/pause cycle.
    @Relationship(deleteRule: .cascade, inverse: \Fettina.task)
    var fettinas: [Fettina] = []

    // Where this task sits on the day's to-do list, if it does. Deleting the task
    // (or anything above it) takes its list row with it.
    @Relationship(deleteRule: .cascade, inverse: \ToDoListItem.taskItem)
    var toDoListItems: [ToDoListItem] = []

    // Total focused time on this task: not stored, summed from its fettinas.
    var secondsWorked: Int {
        fettinas.reduce(0) { $0 + $1.secondsWorked }
    }

    init(
        detail: String,
        sortOrder: Int = 0,
        creationDate: Date = .now,
        completionDate: Date? = nil,
        isComplete: Bool = false
    ) {
        self.detail = detail
        self.sortOrder = sortOrder
        self.creationDate = creationDate
        self.completionDate = completionDate
        self.isComplete = isComplete
    }
}
