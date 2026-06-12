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
    var secondsWorked: Int   // total focused time logged against this task
    var creationDate: Date
    var completionDate: Date?
    var isComplete: Bool

    var step: Step?   // inverse → Step.tasks

    init(
        detail: String,
        sortOrder: Int = 0,
        secondsWorked: Int = 0,
        creationDate: Date = .now,
        completionDate: Date? = nil,
        isComplete: Bool = false
    ) {
        self.detail = detail
        self.sortOrder = sortOrder
        self.secondsWorked = secondsWorked
        self.creationDate = creationDate
        self.completionDate = completionDate
        self.isComplete = isComplete
    }
}
