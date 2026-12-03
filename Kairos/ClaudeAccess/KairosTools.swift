//
//  KairosTools.swift
//  Kairos
//
//  The tools Claude Code is offered: their names, descriptions and argument
//  schemas, and which method answers each. The reading is in
//  KairosTools+Read.swift, the writing in KairosTools+Write.swift.
//

import Foundation
import SwiftData

// An error whose text goes back to Claude, so it should say how to fix the call.
struct ToolError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

final class KairosTools {
    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    private struct Tool {
        let name: String
        let description: String
        var properties: [String: Any] = [:]
        var required: [String] = []
        var readOnly = false
        var destructive = false
        let run: (KairosTools, [String: Any]) throws -> Any
    }

    func has(_ name: String) -> Bool {
        Self.tools.contains { $0.name == name }
    }

    func call(_ name: String, _ arguments: [String: Any]) throws -> Any {
        guard let tool = Self.tools.first(where: { $0.name == name }) else {
            throw ToolError("Unknown tool: \(name)")
        }
        for key in arguments.keys where tool.properties[key] == nil {
            throw ToolError("\(name) has no argument '\(key)'.")
        }
        for key in tool.required where arguments[key] == nil {
            throw ToolError("\(name) needs the argument '\(key)'.")
        }
        return try tool.run(self, arguments)
    }

    var definitions: [[String: Any]] {
        Self.tools.map { tool in
            [
                "name": tool.name,
                "description": tool.description,
                "inputSchema": [
                    "type": "object",
                    "properties": tool.properties,
                    "required": tool.required,
                    "additionalProperties": false
                ] as [String: Any],
                "annotations": [
                    "readOnlyHint": tool.readOnly,
                    "destructiveHint": tool.destructive,
                    "openWorldHint": false
                ]
            ]
        }
    }

    // MARK: - Argument schemas

    private static func string(_ description: String) -> [String: Any] {
        ["type": "string", "description": description]
    }

    private static let dateRange: [String: Any] = [
        "from": string("First day, YYYY-MM-DD. Defaults to 13 days before 'to'."),
        "to": string("Last day, YYYY-MM-DD. Defaults to today.")
    ]

    private static let taskIDs: [String: Any] = [
        "task_ids": [
            "type": "array",
            "items": ["type": "string"],
            "description": "Task ids (8 hex characters)."
        ] as [String: Any]
    ]

    private static let itemsDescription = """
        Items in order. Each is an object with "title" and, optionally, "items" for the level below. \
        Milestones may also have "due_date". Levels: milestones (title up to 60 characters) > \
        steps (100) > tasks (100). A string alone is shorthand for {"title": string}.
        """

    private static let items: [String: Any] = [
        "type": "array",
        "description": itemsDescription,
        "items": ["type": ["object", "string"]]
    ]

    // MARK: - The tools

    private static let tools: [Tool] = [
        Tool(name: "get_overview",
             description: "Today at a glance: every goal with status, priority, due date, completion counts and time worked; today's effort and progress; the To Do list. Start here.",
             readOnly: true,
             run: { tools, _ in tools.overview() }),
        Tool(name: "get_goal",
             description: "One goal in full: its milestones, steps and tasks with ids, completion, dates and time worked.",
             properties: ["goal_id": string("A goal id such as G3.")],
             required: ["goal_id"],
             readOnly: true,
             run: { try $0.goalTree($1) }),
        Tool(name: "get_effort",
             description: "Effort per day over a range: completed pomodoros, hours, partial pomodoros, interruptions and start times. Effort is day-wide, not per goal.",
             properties: dateRange,
             readOnly: true,
             run: { try $0.effort($1) }),
        Tool(name: "get_progress",
             description: "Progress per day over a range: tasks, steps and milestones completed, and time worked on tasks broken down by goal.",
             properties: dateRange,
             readOnly: true,
             run: { try $0.progress($1) }),
        Tool(name: "create_goal",
             description: "Create a goal, optionally with its whole plan of milestones, steps and tasks. It starts Idle at the lowest priority.",
             properties: [
                "title": string("Up to 40 characters."),
                "detail": string("Up to 100 characters."),
                "due_date": string("YYYY-MM-DD or YYYY-MM-DDTHH:MM."),
                "milestones": items
             ],
             required: ["title"],
             run: { try $0.createGoal($1) }),
        Tool(name: "add_items",
             description: "Add to the end of a goal (milestones), a milestone (steps) or a step (tasks), with anything nested under them.",
             properties: ["parent_id": string("Goal, milestone or step id."), "items": items],
             required: ["parent_id", "items"],
             run: { try $0.addItems($1) }),
        Tool(name: "update_item",
             description: "Change a goal, milestone, step or task: its wording, dates, order or (goals) status. Only the fields given are changed.",
             properties: [
                "id": string("Goal, milestone, step or task id."),
                "title": string("New title; for a step or task, its text."),
                "detail": string("Goals only."),
                "due_date": string("Goals and milestones. YYYY-MM-DD or YYYY-MM-DDTHH:MM; empty string clears it."),
                "start_date": string("Goals and milestones. Same format; empty string clears it."),
                "status": ["type": "string", "enum": ["Idle", "In Progress"],
                           "description": "Goals only. To accomplish a goal use set_complete."] as [String: Any],
                "position": ["type": "integer", "minimum": 1,
                             "description": "New 1-based place among its siblings; for a goal, its priority."] as [String: Any]
             ],
             required: ["id"],
             run: { try $0.updateItem($1) }),
        Tool(name: "set_complete",
             description: "Complete or reopen a goal, milestone, step or task. Completing needs everything under it complete. Only on the user's word that the work is done.",
             properties: [
                "id": string("Goal, milestone, step or task id."),
                "complete": ["type": "boolean"]
             ],
             required: ["id", "complete"],
             run: { try $0.setComplete($1) }),
        Tool(name: "delete_item",
             description: "Permanently delete a goal, milestone, step or task, everything under it and its recorded time. Cannot be undone: confirm with the user first.",
             properties: [
                "id": string("Goal, milestone, step or task id."),
                "title": string("The item's exact current title or text, to guard against a wrong id.")
             ],
             required: ["id", "title"],
             destructive: true,
             run: { try $0.deleteItem($1) }),
        Tool(name: "add_to_todo",
             description: "Put incomplete tasks on today's To Do list.",
             properties: taskIDs,
             required: ["task_ids"],
             run: { try $0.addToToDo($1) }),
        Tool(name: "remove_from_todo",
             description: "Take tasks off today's To Do list. The tasks themselves are untouched.",
             properties: taskIDs,
             required: ["task_ids"],
             run: { try $0.removeFromToDo($1) })
    ]
}
