//
//  Fettina.swift
//  Kairos
//

import Foundation
import SwiftData

// A "small slice" of a pomodoro: one uninterrupted stretch of work on a task.
// Every Play/Resume starts a new fettina; Pause (or the pomodoro running out,
// or leaving the task) closes it. A task's worked time is the sum of its fettinas.
@Model
final class Fettina {
    var startTime: Date          // when Play/Resume was tapped; also the creation time
    var endTime: Date?           // nil while this slice is still running
    var secondsWorked: Int = 0   // seconds counted during this slice

    var task: TaskItem?   // inverse → TaskItem.fettinas

    init(startTime: Date = .now) {
        self.startTime = startTime
    }
}
