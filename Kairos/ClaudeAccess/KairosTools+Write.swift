//
//  KairosTools+Write.swift
//  Kairos
//
//  The setters. They follow the same rules as the views: the same length limits,
//  the same ordering and priority numbering, and completion only from the bottom
//  of the tree up. Every argument is checked before anything is changed, so a
//  rejected call leaves the data as it was. Pomodoros and fettinas have no
//  setters: the record of work is only ever made by working.
//

import Foundation
import SwiftData

extension Notification.Name {
    // Posted before Claude deletes a goal, milestone, step or task, so the window
    // can step off any screen that is showing it. The object is the Goal it is in
    // or is.
    static let claudeAccessWillDelete = Notification.Name("ClaudeAccess.willDelete")
}

// The longest text each level accepts, as in the views' fields.
private enum Limit {
    static let goalTitle = 40
    static let goalDetail = 100
    static let milestone = 60
    static let step = 100
    static let task = 100
}

// A checked, not yet saved, milestone / step / task and what goes under it.
private struct Draft {
    var title: String
    var dueDate: Date?
    var children: [Draft]
}

private enum Level: Int {
    case milestone = 0, step, task

    var limit: Int {
        switch self {
        case .milestone: Limit.milestone
        case .step: Limit.step
        case .task: Limit.task
        }
    }

    var name: String { "\(self)" }
}

extension KairosTools {

    // MARK: - Arguments

    func optionalString(_ arguments: [String: Any], _ key: String) throws -> String? {
        guard let value = arguments[key] else { return nil }
        guard let text = value as? String else { throw ToolError("'\(key)' must be a string.") }
        return text
    }

    func requiredString(_ arguments: [String: Any], _ key: String) throws -> String {
        guard let text = try optionalString(arguments, key) else {
            throw ToolError("'\(key)' is required.")
        }
        return text
    }

    private func checked(_ text: String, _ what: String, limit: Int) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ToolError("A \(what) can't be empty.") }
        guard trimmed.count <= limit else {
            throw ToolError("This \(what) is \(trimmed.count) characters; the limit is \(limit): \(trimmed)")
        }
        return trimmed
    }

    private func drafts(_ value: Any?, at level: Level) throws -> [Draft] {
        guard let value else { return [] }
        guard let list = value as? [Any] else { throw ToolError("Items must be an array.") }
        return try list.map { element in
            let object: [String: Any]
            if let title = element as? String {
                object = ["title": title]
            } else if let dictionary = element as? [String: Any] {
                object = dictionary
            } else {
                throw ToolError("Each item must be an object or a string.")
            }
            for key in object.keys where !["title", "due_date", "items"].contains(key) {
                throw ToolError("An item has no field '\(key)'. Use title, items and, on milestones, due_date.")
            }

            var draft = Draft(
                title: try checked(try requiredString(object, "title"), level.name, limit: level.limit),
                children: [])
            if let due = try optionalString(object, "due_date") {
                guard level == .milestone else { throw ToolError("Only goals and milestones have due dates.") }
                draft.dueDate = try parseDate(due, endOfDay: true)
            }
            if let children = object["items"] {
                guard let below = Level(rawValue: level.rawValue + 1) else {
                    throw ToolError("Tasks have nothing under them.")
                }
                draft.children = try drafts(children, at: below)
            }
            return draft
        }
    }

    private func save() throws {
        do {
            try context.save()
        } catch {
            throw ToolError("The change could not be saved: \(error.localizedDescription)")
        }
    }

    // MARK: - Creating

    // Appended through the parent's relationship, as the views do, so any screen
    // showing the parent updates at once. Adding under something already complete
    // would break "complete means all of it is", so callers check first.
    private func insert(_ drafts: [Draft], into goal: Goal) {
        for draft in drafts {
            let milestone = Milestone(title: draft.title, sortOrder: goal.milestones.count,
                                      dueDate: draft.dueDate)
            context.insert(milestone)
            goal.milestones.append(milestone)
            insert(draft.children, into: milestone)
        }
    }

    private func insert(_ drafts: [Draft], into milestone: Milestone) {
        for draft in drafts {
            let step = Step(detail: draft.title, sortOrder: milestone.steps.count)
            context.insert(step)
            milestone.steps.append(step)
            insert(draft.children, into: step)
        }
    }

    private func insert(_ drafts: [Draft], into step: Step) {
        for draft in drafts {
            let task = TaskItem(detail: draft.title, sortOrder: step.tasks.count)
            context.insert(task)
            step.tasks.append(task)
        }
    }

    func createGoal(_ arguments: [String: Any]) throws -> Any {
        let title = try checked(try requiredString(arguments, "title"), "goal title", limit: Limit.goalTitle)
        let detail = try optionalString(arguments, "detail").map {
            try checked($0, "goal detail", limit: Limit.goalDetail)
        }
        let due = try optionalString(arguments, "due_date").map { try parseDate($0, endOfDay: true) }
        let milestones = try drafts(arguments["milestones"], at: .milestone)

        let goal = Goal(title: title, priority: (orderedGoals.map(\.priority).max() ?? 0) + 1,
                        dueDate: due)
        if let detail { goal.detail = detail }
        context.insert(goal)
        insert(milestones, into: goal)
        try save()
        return goalTree(goal)
    }

    func addItems(_ arguments: [String: Any]) throws -> Any {
        let parent = try item(try requiredString(arguments, "parent_id"))
        let value = arguments["items"]

        func requireOpen(_ complete: Bool) throws {
            guard !complete else { throw ToolError("'\(parent.title)' is complete; reopen it before adding to it.") }
        }

        switch parent {
        case .goal(let goal):
            try requireOpen(goal.isComplete)
            insert(try drafts(value, at: .milestone), into: goal)
            try save()
            return goalTree(goal)
        case .milestone(let milestone):
            try requireOpen(milestone.isComplete)
            insert(try drafts(value, at: .step), into: milestone)
            try save()
            return milestoneTree(milestone)
        case .step(let step):
            try requireOpen(step.isComplete)
            insert(try drafts(value, at: .task), into: step)
            try save()
            return stepTree(step)
        case .task:
            throw ToolError("Tasks have nothing under them.")
        }
    }

    // MARK: - Updating

    func updateItem(_ arguments: [String: Any]) throws -> Any {
        let target = try item(try requiredString(arguments, "id"))
        let title = try optionalString(arguments, "title")
        let detail = try optionalString(arguments, "detail")
        let status = try optionalString(arguments, "status")
        let position: Int? = try arguments["position"].map {
            guard let number = $0 as? Int, number >= 1 else {
                throw ToolError("'position' must be a whole number, 1 or more.")
            }
            return number
        }
        // Outer nil: not given. Inner nil: given empty, which clears the date.
        func date(_ key: String, endOfDay: Bool) throws -> Date?? {
            guard let text = try optionalString(arguments, key) else { return nil }
            return text.isEmpty ? .some(nil) : .some(try parseDate(text, endOfDay: endOfDay))
        }
        let due = try date("due_date", endOfDay: true)
        let start = try date("start_date", endOfDay: false)

        switch target {
        case .goal(let goal):
            let newTitle = try title.map { try checked($0, "goal title", limit: Limit.goalTitle) }
            let newDetail = try detail.map { try checked($0, "goal detail", limit: Limit.goalDetail) }
            var newStatus: GoalStatus?
            if let status {
                guard let value = GoalStatus(rawValue: status), value != .accomplished else {
                    throw ToolError("'status' is Idle or In Progress. To accomplish a goal use set_complete.")
                }
                guard !goal.isComplete else { throw ToolError("This goal is accomplished; reopen it first.") }
                newStatus = value
            }
            if let newTitle { goal.title = newTitle }
            if let newDetail { goal.detail = newDetail }
            if let newStatus { goal.status = newStatus }
            if let due { goal.dueDate = due }
            if let start { goal.startDate = start }
            if let position {
                for (index, goal) in moved(goal, to: position, in: orderedGoals).enumerated() {
                    goal.priority = index + 1
                }
            }
            try save()
            return goalSummary(goal)

        case .milestone(let milestone):
            guard detail == nil, status == nil else { throw ToolError("Only goals have 'detail' and 'status'.") }
            let newTitle = try title.map { try checked($0, "milestone", limit: Limit.milestone) }
            if let newTitle { milestone.title = newTitle }
            if let due { milestone.dueDate = due }
            if let start { milestone.startDate = start }
            if let position, let siblings = milestone.goal?.milestones {
                let ordered = siblings.sorted { $0.sortOrder < $1.sortOrder }
                for (index, milestone) in moved(milestone, to: position, in: ordered).enumerated() {
                    milestone.sortOrder = index
                }
            }
            try save()
            return milestoneTree(milestone)

        case .step(let step):
            try requireTitleAndPositionOnly(detail, status, due, start)
            let newTitle = try title.map { try checked($0, "step", limit: Limit.step) }
            if let newTitle { step.detail = newTitle }
            if let position, let siblings = step.milestone?.steps {
                let ordered = siblings.sorted { $0.sortOrder < $1.sortOrder }
                for (index, step) in moved(step, to: position, in: ordered).enumerated() {
                    step.sortOrder = index
                }
            }
            try save()
            return stepTree(step)

        case .task(let task):
            try requireTitleAndPositionOnly(detail, status, due, start)
            let newTitle = try title.map { try checked($0, "task", limit: Limit.task) }
            if let newTitle { task.detail = newTitle }
            if let position, let siblings = task.step?.tasks {
                let ordered = siblings.sorted { $0.sortOrder < $1.sortOrder }
                for (index, task) in moved(task, to: position, in: ordered).enumerated() {
                    task.sortOrder = index
                }
            }
            try save()
            return taskTree(task)
        }
    }

    private func requireTitleAndPositionOnly(_ detail: String?, _ status: String?,
                                             _ due: Date??, _ start: Date??) throws {
        guard detail == nil, status == nil, due == nil, start == nil else {
            throw ToolError("Steps and tasks have only 'title' and 'position'.")
        }
    }

    private func moved<T: AnyObject>(_ element: T, to position: Int, in ordered: [T]) -> [T] {
        var result = ordered.filter { $0 !== element }
        result.insert(element, at: min(position - 1, result.count))
        return result
    }

    // MARK: - Completing

    func setComplete(_ arguments: [String: Any]) throws -> Any {
        let target = try item(try requiredString(arguments, "id"))
        guard let complete = arguments["complete"] as? Bool else {
            throw ToolError("'complete' must be true or false.")
        }
        let date: Date? = complete ? .now : nil

        // Completing needs the level below complete; reopening needs the level
        // above open.
        func check(isComplete: Bool, children: [Bool]?, parentComplete: Bool?) throws {
            guard isComplete != complete else {
                throw ToolError("'\(target.title)' is already \(complete ? "complete" : "open").")
            }
            if complete, let children, children.isEmpty || !children.allSatisfy({ $0 }) {
                throw ToolError("'\(target.title)' can be completed only once everything under it is complete.")
            }
            if !complete, parentComplete == true {
                throw ToolError("What '\(target.title)' belongs to is complete; reopen that first.")
            }
        }

        switch target {
        case .goal(let goal):
            try check(isComplete: goal.isComplete, children: goal.milestones.map(\.isComplete),
                      parentComplete: nil)
            goal.isComplete = complete
            goal.completionDate = date
            goal.status = complete ? .accomplished : (goal.startDate == nil ? .idle : .inProgress)
            try save()
            return goalSummary(goal)
        case .milestone(let milestone):
            try check(isComplete: milestone.isComplete, children: milestone.steps.map(\.isComplete),
                      parentComplete: milestone.goal?.isComplete)
            milestone.isComplete = complete
            milestone.completionDate = date
            try save()
            return milestoneTree(milestone)
        case .step(let step):
            try check(isComplete: step.isComplete, children: step.tasks.map(\.isComplete),
                      parentComplete: step.milestone?.isComplete)
            step.isComplete = complete
            step.completionDate = date
            try save()
            return stepTree(step)
        case .task(let task):
            try check(isComplete: task.isComplete, children: nil, parentComplete: task.step?.isComplete)
            task.isComplete = complete
            task.completionDate = date
            if complete { recordDailyTaskMax() }
            try save()
            return taskTree(task)
        }
    }

    // Keeps the best-day record as TaskPomodoroView does when a task is checked off.
    private func recordDailyTaskMax() {
        let best = TaskItem.completedByDay(fetchAll(TaskItem.self)).values.max() ?? 0
        let performance = UserProfile.getInstance(in: context).performance
        if best > performance.maxDailyTasksCompleted {
            performance.maxDailyTasksCompleted = best
        }
    }

    // MARK: - Deleting

    func deleteItem(_ arguments: [String: Any]) throws -> Any {
        let id = try requiredString(arguments, "id")
        let target = try item(id)
        let title = try requiredString(arguments, "title")
        guard title == target.title else {
            throw ToolError("\(id) is '\(target.title)', not '\(title)'. Nothing was deleted.")
        }
        let tasks = target.tasks
        // An open slice younger than a pomodoro is a timer counting down right now.
        let running = tasks.flatMap(\.fettinas).contains {
            $0.endTime == nil && Date.now.timeIntervalSince($0.startTime) < Double(Pomodoro.limitSeconds)
        }
        guard !running else {
            throw ToolError("A timer is running on '\(target.title)'. Pause it first.")
        }

        let secondsLost = tasks.reduce(0) { $0 + $1.secondsWorked }
        let goal: Goal? = switch target {
        case .goal(let goal): goal
        case .milestone(let milestone): milestone.goal
        case .step(let step): step.milestone?.goal
        case .task(let task): task.step?.milestone?.goal
        }
        NotificationCenter.default.post(name: .claudeAccessWillDelete, object: goal,
                                        userInfo: ["isGoal": id.hasPrefix("G")])

        // Removed from the parent first so lists refresh at once, then the
        // survivors are renumbered, as the views do.
        switch target {
        case .goal(let goal):
            let survivors = orderedGoals.filter { $0 !== goal }
            context.delete(goal)
            for (index, goal) in survivors.enumerated() { goal.priority = index + 1 }
        case .milestone(let milestone):
            let parent = milestone.goal
            parent?.milestones.removeAll { $0 === milestone }
            context.delete(milestone)
            let survivors = parent?.milestones.sorted { $0.sortOrder < $1.sortOrder } ?? []
            for (index, milestone) in survivors.enumerated() { milestone.sortOrder = index }
        case .step(let step):
            let parent = step.milestone
            parent?.steps.removeAll { $0 === step }
            context.delete(step)
            let survivors = parent?.steps.sorted { $0.sortOrder < $1.sortOrder } ?? []
            for (index, step) in survivors.enumerated() { step.sortOrder = index }
        case .task(let task):
            let parent = task.step
            parent?.tasks.removeAll { $0 === task }
            context.delete(task)
            let survivors = parent?.tasks.sorted { $0.sortOrder < $1.sortOrder } ?? []
            for (index, task) in survivors.enumerated() { task.sortOrder = index }
        }
        try save()
        return ["deleted": id, "title": title, "recorded_seconds_removed": secondsLost] as [String: Any]
    }

    // MARK: - To Do list

    private func tasks(_ arguments: [String: Any]) throws -> [TaskItem] {
        guard let ids = arguments["task_ids"] as? [String], !ids.isEmpty else {
            throw ToolError("'task_ids' must be a non-empty array of task ids.")
        }
        return try ids.map { try task($0) }
    }

    func addToToDo(_ arguments: [String: Any]) throws -> Any {
        let tasks = try tasks(arguments)
        for task in tasks where task.isComplete {
            throw ToolError("'\(task.detail)' is already complete.")
        }
        let list = ToDoList.getInstance(in: context)
        tasks.forEach { list.add($0, in: context) }
        try save()
        return ["todo_list": toDoList()]
    }

    func removeFromToDo(_ arguments: [String: Any]) throws -> Any {
        let tasks = try tasks(arguments)
        if let list = existingToDoList {
            for task in tasks {
                task.toDoListItems.forEach { list.remove($0, in: context) }
            }
        }
        try save()
        return ["todo_list": toDoList()]
    }
}
