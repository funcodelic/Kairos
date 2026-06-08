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
    var creationDate: Date
    var completionDate: Date?

    var milestone: Milestone?   // inverse → Milestone.steps

    @Relationship(deleteRule: .cascade, inverse: \TaskItem.step)
    var tasks: [TaskItem] = []

    init(
        detail: String,
        creationDate: Date = .now,
        completionDate: Date? = nil
    ) {
        self.detail = detail
        self.creationDate = creationDate
        self.completionDate = completionDate
    }
}
