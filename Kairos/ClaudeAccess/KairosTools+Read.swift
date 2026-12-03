//
//  KairosTools+Read.swift
//  Kairos
//
//  The getters: the app's data as JSON for Claude. Progress (per goal) and Effort
//  (per day) are reported separately, as the app keeps them.
//

import Foundation
import SwiftData

extension KairosTools {

    // MARK: - Overview

    func overview() -> [String: Any] {
        let now = Date.now
        let today = Calendar.current.startOfDay(for: now)
        let performance = fetchAll(UserProfile.self)
            .min { $0.creationDate < $1.creationDate }?.performance

        return [
            "now": timeString(now),
            "goals": orderedGoals.map { goalSummary($0) },
            "effort_today": effortDay(today, fetchAll(Pomodoro.self)),
            "progress_today": progressDay(today, tasks: fetchAll(TaskItem.self),
                                          steps: fetchAll(Step.self),
                                          milestones: fetchAll(Milestone.self),
                                          fettinas: fetchAll(Fettina.self)),
            "records": [
                "best_day_effort_hours": performance?.maxDailyHoursWorked ?? 0,
                "best_day_tasks_completed": performance?.maxDailyTasksCompleted ?? 0
            ] as [String: Any],
            "todo_list": toDoList()
        ]
    }

    // Read without ToDoList.getInstance, which creates the list when there is none.
    var existingToDoList: ToDoList? {
        fetchAll(ToDoList.self).min { $0.creationDate < $1.creationDate }
    }

    func toDoList() -> [[String: Any]] {
        (existingToDoList?.orderedGoals ?? []).map { section in
            [
                "goal_id": section.goal.map { ref($0) } ?? "",
                "goal": section.goalTitle,
                "tasks": section.orderedItems.compactMap { item -> [String: Any]? in
                    guard let task = item.taskItem else { return nil }
                    return [
                        "id": ref(task),
                        "title": task.detail,
                        "done": item.isDone,
                        "seconds_worked_today": item.secondsWorked
                    ]
                }
            ]
        }
    }

    // MARK: - The goal tree

    func goalSummary(_ goal: Goal) -> [String: Any] {
        let tasks = ItemRef.goal(goal).tasks
        var summary: [String: Any] = [
            "id": ref(goal),
            "title": goal.title,
            "detail": goal.detail,
            "status": goal.status.rawValue,
            "priority": goal.priority,
            "created": timeString(goal.creationDate),
            "milestones_complete": "\(goal.milestones.filter(\.isComplete).count) of \(goal.milestones.count)",
            "tasks_complete": "\(tasks.filter(\.isComplete).count) of \(tasks.count)",
            "time_worked": WorkedTime.compact(goal.secondsWorked),
            "seconds_worked": goal.secondsWorked
        ]
        addDates(to: &summary, start: goal.startDate, due: goal.dueDate, completed: goal.completionDate)
        return summary
    }

    func goalTree(_ arguments: [String: Any]) throws -> Any {
        let goal = try goal(try requiredString(arguments, "goal_id"))
        return goalTree(goal)
    }

    func goalTree(_ goal: Goal) -> [String: Any] {
        var tree = goalSummary(goal)
        tree["milestones"] = goal.milestones
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { milestoneTree($0) }
        return tree
    }

    func milestoneTree(_ milestone: Milestone) -> [String: Any] {
        var tree: [String: Any] = [
            "id": ref(milestone),
            "title": milestone.title,
            "complete": milestone.isComplete,
            "seconds_worked": milestone.secondsWorked,
            "steps": milestone.steps.sorted { $0.sortOrder < $1.sortOrder }.map { stepTree($0) }
        ]
        addDates(to: &tree, start: milestone.startDate, due: milestone.dueDate,
                 completed: milestone.completionDate)
        return tree
    }

    func stepTree(_ step: Step) -> [String: Any] {
        var tree: [String: Any] = [
            "id": ref(step),
            "title": step.detail,
            "complete": step.isComplete,
            "seconds_worked": step.secondsWorked,
            "tasks": step.tasks.sorted { $0.sortOrder < $1.sortOrder }.map { taskTree($0) }
        ]
        addDates(to: &tree, start: nil, due: nil, completed: step.completionDate)
        return tree
    }

    func taskTree(_ task: TaskItem) -> [String: Any] {
        var tree: [String: Any] = [
            "id": ref(task),
            "title": task.detail,
            "complete": task.isComplete,
            "seconds_worked": task.secondsWorked,
            "on_todo_list": !task.toDoListItems.isEmpty
        ]
        addDates(to: &tree, start: nil, due: nil, completed: task.completionDate)
        return tree
    }

    private func addDates(to object: inout [String: Any], start: Date?, due: Date?, completed: Date?) {
        if let start { object["start_date"] = timeString(start) }
        if let due { object["due_date"] = timeString(due) }
        if let completed { object["completed"] = timeString(completed) }
    }

    // MARK: - Effort and progress over days

    private func days(_ arguments: [String: Any]) throws -> [Date] {
        let calendar = Calendar.current
        let to = try optionalString(arguments, "to").map { try parseDate($0, endOfDay: false) } ?? .now
        let last = calendar.startOfDay(for: to)
        let from = try optionalString(arguments, "from").map { try parseDate($0, endOfDay: false) }
            ?? calendar.date(byAdding: .day, value: -13, to: last)!
        var day = calendar.startOfDay(for: from)
        guard day <= last else { throw ToolError("'from' is after 'to'.") }

        var days: [Date] = []
        while day <= last {
            days.append(day)
            guard days.count <= 366 else { throw ToolError("Ask for at most 366 days at a time.") }
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        return days
    }

    func effort(_ arguments: [String: Any]) throws -> Any {
        let pomodoros = fetchAll(Pomodoro.self)
        let days = try days(arguments).map { effortDay($0, pomodoros) }
        return [
            "note": "A completed pomodoro is 30 minutes of effort, counted on the day it started.",
            "total_completed_pomodoros": days.reduce(0) { $0 + ($1["completed_pomodoros"] as? Int ?? 0) },
            "days": days
        ] as [String: Any]
    }

    // The same rule as the effort charts: only completed pomodoros count as hours.
    func effortDay(_ day: Date, _ pomodoros: [Pomodoro]) -> [String: Any] {
        let started = pomodoros
            .filter { $0.startedAt.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false }
            .sorted { $0.startedAt! < $1.startedAt! }
        let completed = started.filter(\.isComplete)
        return [
            "date": dayString(day),
            "completed_pomodoros": completed.count,
            "hours": Double(completed.count) * 0.5,
            "pomodoros": started.map { pomodoro -> [String: Any] in
                [
                    "started": timeString(pomodoro.startedAt!),
                    "completed": pomodoro.isComplete,
                    "seconds_worked": pomodoro.secondsWorked,
                    "interruptions": pomodoro.numberOfInterrupts
                ]
            }
        ]
    }

    func progress(_ arguments: [String: Any]) throws -> Any {
        let tasks = fetchAll(TaskItem.self)
        let steps = fetchAll(Step.self)
        let milestones = fetchAll(Milestone.self)
        let fettinas = fetchAll(Fettina.self)
        return [
            "days": try days(arguments).map {
                progressDay($0, tasks: tasks, steps: steps, milestones: milestones, fettinas: fettinas)
            }
        ]
    }

    func progressDay(_ day: Date, tasks: [TaskItem], steps: [Step], milestones: [Milestone],
                     fettinas: [Fettina]) -> [String: Any] {
        func onDay(_ date: Date?) -> Bool {
            date.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false
        }

        var secondsByGoal: [PersistentIdentifier: (goal: Goal, seconds: Int)] = [:]
        for fettina in fettinas where onDay(fettina.startTime) {
            guard let goal = fettina.task?.step?.milestone?.goal else { continue }
            secondsByGoal[goal.persistentModelID, default: (goal, 0)].seconds += fettina.secondsWorked
        }

        return [
            "date": dayString(day),
            "tasks_completed": tasks
                .filter { $0.isComplete && onDay($0.completionDate) }
                .map { ["id": ref($0), "title": $0.detail] },
            "steps_completed": steps
                .filter { $0.isComplete && onDay($0.completionDate) }
                .map { ["id": ref($0), "title": $0.detail] },
            "milestones_completed": milestones
                .filter { $0.isComplete && onDay($0.completionDate) }
                .map { ["id": ref($0), "title": $0.title] },
            "time_worked_by_goal": secondsByGoal.values
                .sorted { $0.goal.priority < $1.goal.priority }
                .map { ["goal_id": ref($0.goal), "goal": $0.goal.title, "seconds_worked": $0.seconds] as [String: Any] }
        ]
    }
}
