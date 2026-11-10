//
//  UserPerformance.swift
//  Kairos
//
//  Simple performance metrics for the user. The maximums are placeholders for now;
//  a later session will calculate and set them from the Pomodoro history.
//

import Foundation
import SwiftData

@Model
final class UserPerformance {
    var maxDailyHoursWorked: Double = 0
    var maxWeeklyHoursWorked: Double = 0
    var maxMonthlyHoursWorked: Double = 0

    var profile: UserProfile?

    init(
        maxDailyHoursWorked: Double = 0,
        maxWeeklyHoursWorked: Double = 0,
        maxMonthlyHoursWorked: Double = 0
    ) {
        self.maxDailyHoursWorked = maxDailyHoursWorked
        self.maxWeeklyHoursWorked = maxWeeklyHoursWorked
        self.maxMonthlyHoursWorked = maxMonthlyHoursWorked
    }
}
