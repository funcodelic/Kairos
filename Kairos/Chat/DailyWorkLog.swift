//
//  DailyWorkLog.swift
//  Kairos
//
//  One day's running conversation with the coach: check in, report, consult, and
//  come back to it through the day. There is one log per calendar day, and it owns
//  its messages directly.
//

import Foundation
import SwiftData

@Model
final class DailyWorkLog {
    // The day this log is for, stored as that day's midnight so a day has exactly
    // one value to match on.
    var date: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \Message.log)
    var messages: [Message] = []

    init(date: Date = .now) {
        self.date = Calendar.current.startOfDay(for: date)
    }

    // The conversation in the order it happened.
    var orderedMessages: [Message] {
        messages.sorted { $0.timestamp < $1.timestamp }
    }

    // "Sat Nov 14". Spelled out by hand because the system's abbreviated style
    // puts a comma after the weekday.
    var title: String {
        date.formatted(.verbatim(
            "\(weekday: .abbreviated) \(month: .abbreviated) \(day: .defaultDigits)",
            locale: .current, timeZone: .current, calendar: .current
        ))
    }

    // Today's log, created the first time it's asked for. The only way a log is
    // made, which is what keeps it to one per day. (If duplicates ever appear,
    // the first found wins.)
    static func today(in context: ModelContext) -> DailyWorkLog {
        let start = Calendar.current.startOfDay(for: .now)
        var descriptor = FetchDescriptor<DailyWorkLog>(predicate: #Predicate { $0.date == start })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let log = DailyWorkLog(date: start)
        context.insert(log)
        try? context.save()
        return log
    }
}
