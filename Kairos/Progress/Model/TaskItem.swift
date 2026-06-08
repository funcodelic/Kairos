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
    var creationDate: Date
    var completionDate: Date?

    var step: Step?   // inverse → Step.tasks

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
