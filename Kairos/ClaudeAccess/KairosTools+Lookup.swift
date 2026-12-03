//
//  KairosTools+Lookup.swift
//  Kairos
//
//  How Claude names things. Tasks already have a UUID, and are known by its first
//  8 characters, as on the shared To Do list. Goals, milestones and steps have no
//  id of their own, so theirs is the store's row number behind a letter (G3, M7,
//  S12). Both stay the same across launches.
//

import Foundation
import SwiftData

enum ItemRef {
    case goal(Goal)
    case milestone(Milestone)
    case step(Step)
    case task(TaskItem)

    var title: String {
        switch self {
        case .goal(let goal): goal.title
        case .milestone(let milestone): milestone.title
        case .step(let step): step.detail
        case .task(let task): task.detail
        }
    }

    var tasks: [TaskItem] {
        switch self {
        case .goal(let goal): goal.milestones.flatMap(\.steps).flatMap(\.tasks)
        case .milestone(let milestone): milestone.steps.flatMap(\.tasks)
        case .step(let step): step.tasks
        case .task(let task): [task]
        }
    }
}

extension KairosTools {
    func ref(_ goal: Goal) -> String { "G" + rowKey(goal) }
    func ref(_ milestone: Milestone) -> String { "M" + rowKey(milestone) }
    func ref(_ step: Step) -> String { "S" + rowKey(step) }
    func ref(_ task: TaskItem) -> String { String(task.id.uuidString.prefix(8)) }

    // The row number out of the persistent identifier. SwiftData exposes it only
    // through the identifier's encoded form; if that ever changes shape, the whole
    // encoded identifier stands in, which still finds the row.
    private func rowKey(_ model: any PersistentModel) -> String {
        guard let data = try? JSONEncoder().encode(model.persistentModelID) else { return "?" }
        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let implementation = root["implementation"] as? [String: Any],
           let key = implementation["primaryKey"] as? String,
           key.hasPrefix("p") {
            return String(key.dropFirst())
        }
        return data.base64EncodedString()
    }

    func fetchAll<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    // Goals in the order the sidebar shows them.
    var orderedGoals: [Goal] {
        fetchAll(Goal.self).sorted {
            ($0.priority, $0.creationDate) < ($1.priority, $1.creationDate)
        }
    }

    func goal(_ id: String) throws -> Goal {
        guard let goal = fetchAll(Goal.self).first(where: { ref($0) == id }) else {
            throw ToolError("No goal has the id '\(id)'. get_overview lists them.")
        }
        return goal
    }

    func task(_ id: String) throws -> TaskItem {
        let wanted = id.uppercased()
        let matches = wanted.count < 8 ? [] : fetchAll(TaskItem.self).filter {
            $0.id.uuidString.hasPrefix(wanted)
        }
        guard matches.count <= 1 else {
            throw ToolError("'\(id)' matches more than one task; use the full UUID.")
        }
        guard let task = matches.first else {
            throw ToolError("No task has the id '\(id)'. get_goal lists them.")
        }
        return task
    }

    func item(_ id: String) throws -> ItemRef {
        switch id.first {
        case "G":
            return .goal(try goal(id))
        case "M":
            if let milestone = fetchAll(Milestone.self).first(where: { ref($0) == id }) {
                return .milestone(milestone)
            }
        case "S":
            if let step = fetchAll(Step.self).first(where: { ref($0) == id }) {
                return .step(step)
            }
        default:
            return .task(try task(id))
        }
        throw ToolError("Nothing has the id '\(id)'. get_goal lists current ids.")
    }

    // MARK: - Dates

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = format
        formatter.isLenient = false
        return formatter
    }

    func dayString(_ date: Date) -> String {
        Self.formatter("yyyy-MM-dd").string(from: date)
    }

    func timeString(_ date: Date) -> String {
        Self.formatter("yyyy-MM-dd'T'HH:mm").string(from: date)
    }

    // A day alone means its start or its end, as the caller says.
    func parseDate(_ text: String, endOfDay: Bool) throws -> Date {
        if text.count == 16, let date = Self.formatter("yyyy-MM-dd'T'HH:mm").date(from: text) {
            return date
        }
        if text.count == 10, let day = Self.formatter("yyyy-MM-dd").date(from: text) {
            guard endOfDay else { return day }
            return Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: day) ?? day
        }
        throw ToolError("'\(text)' is not a date. Use YYYY-MM-DD or YYYY-MM-DDTHH:MM.")
    }
}
