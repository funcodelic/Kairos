//
//  Goal.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import Foundation
import SwiftData

// The three lifecycle states a Goal moves through. The raw String doubles as the
// display text and is what SwiftData persists (SwiftData doesn't store enums well,
// so Goal keeps the raw value and exposes the enum via `status`).
enum GoalStatus: String, CaseIterable {
    case idle = "Idle"
    case inProgress = "In Progress"
    case accomplished = "Accomplished"
}

@Model
final class Goal {
    var title: String
    var detail: String
    var creationDate: Date
    // 1-based ordering rank shown to the user; lower number = higher priority.
    // New goals take the next number after the current highest, and deleting a
    // goal closes the gap so the sequence stays contiguous. The `= 1` default
    // also serves as the lightweight-migration value for goals created before
    // priority existed.
    var priority: Int = 1
    var dueDate: Date?
    var startDate: Date?
    var isComplete: Bool
    var completionDate: Date?
    // Persisted raw value backing `status`. Default (and migration default for
    // existing goals) is Idle; use the typed `status` accessor instead of this.
    private var statusRawValue: String = GoalStatus.idle.rawValue

    @Relationship(deleteRule: .cascade, inverse: \Milestone.goal)
    var milestones: [Milestone] = []

    init(
        title: String,
        detail: String = "Achieve the goal",
        creationDate: Date = .now,
        priority: Int = 1,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isComplete: Bool = false,
        completionDate: Date? = nil,
        status: GoalStatus = .idle,
    ) {
        self.title = title
        self.detail = detail
        self.creationDate = creationDate
        self.priority = priority
        self.dueDate = dueDate
        self.startDate = startDate
        self.isComplete = isComplete
        self.completionDate = completionDate
        self.statusRawValue = status.rawValue
    }
}

extension Goal {
    // Typed access to the persisted status. An unrecognized raw value falls back to Idle.
    var status: GoalStatus {
        get { GoalStatus(rawValue: statusRawValue) ?? .idle }
        set { statusRawValue = newValue.rawValue }
    }

    func goalStatusString() -> String {
        status.rawValue
    }
}
