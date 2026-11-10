//
//  WorkAccruing.swift
//  Kairos
//
//  Created by Troy Mulder on 6/11/26.
//

import Foundation

// Worked-time formatting shared across the whole tree, plus the roll-up:
// TaskItem stores its own seconds; Step, Milestone, and Goal sum their children.

enum WorkedTime {
    // Every second accounted for: 45s / 1m 15s / 1h 0m 1s
    static func full(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m \(seconds % 60)s" }
        return "\(seconds / 3600)h \((seconds % 3600) / 60)m \(seconds % 60)s"
    }

    // Minimum units only: 45s / 5m / 1h 5m
    static func compact(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return minutes == 0 ? "\(hours)h" : "\(hours)h \(minutes)m"
    }
}

protocol WorkAccruing {
    var secondsWorked: Int { get }
}

extension WorkAccruing {
    var secondsWorkedString: String { WorkedTime.full(secondsWorked) }
    var minutesWorkedString: String { WorkedTime.compact(secondsWorked) }
}

// TaskItem sums secondsWorked from its fettinas; the rest roll up from their children.
extension TaskItem: WorkAccruing {}

extension Step: WorkAccruing {
    var secondsWorked: Int {
        tasks.reduce(0) { $0 + $1.secondsWorked }
    }
}

extension Milestone: WorkAccruing {
    var secondsWorked: Int {
        steps.reduce(0) { $0 + $1.secondsWorked }
    }
}

extension Goal: WorkAccruing {
    var secondsWorked: Int {
        milestones.reduce(0) { $0 + $1.secondsWorked }
    }
}
