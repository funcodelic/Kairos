//
//  Pomodoro.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import Foundation
import SwiftData

@Model
final class Pomodoro {
    var id: UUID
    var task: String
    var thread: String
    var plannedDate: Date

    var startedAt: Date?
    var cancelledAt: Date?
    var secondsElapsed: Int
    var plannedSeconds: Int          // 1800 = 30 min

    var alarmDate: Date?
    var alarmIdentifier: String?

    var pausedDates: [Date]
    var playedDates: [Date]

    init(
        task: String = "",
        thread: String = "",
        plannedDate: Date = .now,
        plannedSeconds: Int = 1800,
        alarmDate: Date? = nil
    ) {
        self.id = UUID()
        self.task = task
        self.thread = thread
        self.plannedDate = plannedDate
        self.startedAt = nil
        self.cancelledAt = nil
        self.secondsElapsed = 0
        self.plannedSeconds = plannedSeconds
        self.alarmDate = alarmDate
        self.alarmIdentifier = nil
        self.pausedDates = []
        self.playedDates = []
    }

    func recordPlay(_ date: Date = .now)  { playedDates.append(date) }
    func recordPause(_ date: Date = .now) { pausedDates.append(date) }
}
