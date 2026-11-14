//
//  UserPerformance.swift
//  Kairos
//
//  Simple performance metrics for the user. maxDailyHoursWorked is the best day
//  ever, raised when a pomodoro completes (TaskPomodoroView.recordDailyMax); it sets
//  the user's daily effort level. The weekly and monthly maximums are placeholders.
//  maxDailyTasksCompleted is the results counterpart: the most tasks completed in
//  one day, raised when a task is checked complete (TaskPomodoroView.recordDailyTaskMax).
//

import Foundation
import SwiftData

@Model
final class UserPerformance {
    var maxDailyHoursWorked: Double = 0
    var maxWeeklyHoursWorked: Double = 0
    var maxMonthlyHoursWorked: Double = 0
    var maxDailyTasksCompleted: Int = 0

    var profile: UserProfile?

    init(
        maxDailyHoursWorked: Double = 0,
        maxWeeklyHoursWorked: Double = 0,
        maxMonthlyHoursWorked: Double = 0,
        maxDailyTasksCompleted: Int = 0
    ) {
        self.maxDailyHoursWorked = maxDailyHoursWorked
        self.maxWeeklyHoursWorked = maxWeeklyHoursWorked
        self.maxMonthlyHoursWorked = maxMonthlyHoursWorked
        self.maxDailyTasksCompleted = maxDailyTasksCompleted
    }
}
