//
//  Step.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import Foundation
import SwiftData

@Model
final class Step {
    var detail: String
    var sortOrder: Int   // hidden — persists the user's manual ordering within a Milestone
    var creationDate: Date
    var completionDate: Date?
    var isComplete: Bool

    var milestone: Milestone?   // inverse → Milestone.steps

    @Relationship(deleteRule: .cascade, inverse: \TaskItem.step)
    var tasks: [TaskItem] = []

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
