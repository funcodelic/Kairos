//
//  TaskTimerStatus.swift
//  Kairos
//
//  The task timer, mirrored in the macOS menu bar so it can be read from another
//  app or desktop space. TaskPomodoroView publishes here; the item is in the menu
//  bar only while that view is open.
//

import SwiftUI
import Observation

@Observable
final class TaskTimerStatus {
    static let shared = TaskTimerStatus()

    struct Reading {
        var taskDetail: String
        var remaining: TimeInterval
        var isRunning: Bool
    }

    private(set) var reading: Reading?

    // The countdown as both the timer view and the menu bar write it: m:ss, with no
    // leading zero on the minutes.
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // Which view published it, so a view that is going away can't clear the
    // reading of the one that has just replaced it.
    private var owner: UUID?

    // Held while the timer runs, so App Nap doesn't slow the once-a-second tick
    // when Kairos is out of sight.
    private var activity: NSObjectProtocol?

    func show(_ reading: Reading, from owner: UUID) {
        self.owner = owner
        self.reading = reading
        keepAwake(reading.isRunning)
    }

    func clear(from owner: UUID) {
        guard self.owner == owner else { return }
        self.owner = nil
        reading = nil
        keepAwake(false)
    }

    private func keepAwake(_ isRunning: Bool) {
        if isRunning, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep,
                reason: "Task timer running")
        } else if !isRunning, let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }
}

// What shows in the menu bar itself: the pomodoro countdown, as in the timer view.
struct TaskTimerMenuBarLabel: View {
    var body: some View {
        if let reading = TaskTimerStatus.shared.reading {
            Text(TaskTimerStatus.countdown(reading.remaining))
                .monospacedDigit()
        }
    }
}

// The menu that drops down from it.
struct TaskTimerMenu: View {
    var body: some View {
        if let reading = TaskTimerStatus.shared.reading {
            Text(reading.taskDetail)
            Text(reading.isRunning ? "Running" : "Not running")
        }
    }
}
