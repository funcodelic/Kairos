//
//  Milestone.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import Foundation
import SwiftData

@Model
final class Milestone {
    var title: String
    var sortOrder: Int
    var creationDate: Date
    var dueDate: Date?
    var startDate: Date?
    var isComplete: Bool
    var completionDate: Date?

    var goal: Goal?   // inverse → Goal.milestones

    @Relationship(deleteRule: .cascade, inverse: \Step.milestone)
    var steps: [Step] = []

    init(
        title: String,
        sortOrder: Int = 0,
        creationDate: Date = .now,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isComplete: Bool = false,
        completionDate: Date? = nil,
    ) {
        self.title = title
        self.sortOrder = sortOrder
        self.creationDate = creationDate
        self.dueDate = dueDate
        self.startDate = startDate
        self.isComplete = isComplete
        self.completionDate = completionDate
    }
}
