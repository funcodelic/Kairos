//
//  Goal.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import Foundation
import SwiftData

@Model
final class Goal {
    var title: String
    var detail: String
    var creationDate: Date
    var dueDate: Date?
    var startDate: Date?
    var isComplete: Bool
    var completionDate: Date?

    @Relationship(deleteRule: .cascade, inverse: \Milestone.goal)
    var milestones: [Milestone] = []

    init(
        title: String,
        detail: String = "Achieve the goal",
        creationDate: Date = .now,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isComplete: Bool = false,
        completionDate: Date? = nil,
    ) {
        self.title = title
        self.detail = detail
        self.creationDate = creationDate
        self.dueDate = dueDate
        self.startDate = startDate
        self.isComplete = isComplete
        self.completionDate = completionDate
    }
}

extension Goal {
    func goalStatusString() -> String {
        guard self.startDate != nil else { return "Idle" }
        return self.isComplete ? "Accomplished" : "In Progress"
    }
}
