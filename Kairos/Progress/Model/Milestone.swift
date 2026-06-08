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
    var detail: String
    var creationDate: Date
    var dueDate: Date?
    var isComplete: Bool
    var completionDate: Date?

    var goal: Goal?   // inverse → Goal.milestones

    @Relationship(deleteRule: .cascade, inverse: \Step.milestone)
    var steps: [Step] = []

    init(
        title: String,
        detail: String = "",
        creationDate: Date = .now,
        dueDate: Date? = nil,
        isComplete: Bool = false,
        completionDate: Date? = nil,
    ) {
        self.title = title
        self.detail = detail
        self.creationDate = creationDate
        self.dueDate = dueDate
        self.isComplete = isComplete
        self.completionDate = completionDate
    }
}
