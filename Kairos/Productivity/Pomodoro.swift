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
    static let limitSeconds = 1800

    var createdAt: Date
    var startedAt: Date?
    var completedAt: Date?
    var numberOfInterrupts: Int
    var secondsWorked: Int

    init() {
        self.createdAt = Date.now
        self.startedAt = nil
        self.completedAt = nil
        self.numberOfInterrupts = 0
        self.secondsWorked = 0
    }
}

extension Pomodoro {
    var workedTimeString: String {
        let minutes = secondsWorked / 60
        let seconds = secondsWorked % 60
        return "\(minutes)m \(seconds)s"
    }
    
    var startedAtString: String {
        startedAt?.formatted(date: .omitted, time: .shortened) ?? "-"
    }
    var completedAtString: String {
        completedAt?.formatted(date: .omitted, time: .shortened) ?? "-"
    }
    
    var isComplete: Bool {
        isWorked && completedAt != nil
    }
    
    var isWorked: Bool {
        secondsWorked >= Pomodoro.limitSeconds
    }
}
