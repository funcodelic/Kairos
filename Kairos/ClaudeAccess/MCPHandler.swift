//
//  MCPHandler.swift
//  Kairos
//
//  The MCP side of the conversation: JSON-RPC messages in, replies out. It knows
//  the protocol and nothing about goals; KairosTools knows the reverse.
//

import Foundation

final class MCPHandler {
    private let tools: KairosTools

    private static let protocolVersions = ["2025-06-18", "2025-03-26", "2024-11-05"]

    // Sent to Claude when it connects: what it is looking at and the app's rules.
    private static let instructions = """
        Kairos is the user's macOS app for reaching goals through Pomodoro work. \
        These tools read and edit its live data.

        Hierarchy: Goal (id like G3) > Milestone (M7) > Step (S12) > Task (8 hex characters).

        Two separate measures; never mix them. Progress is per goal: time worked on its tasks and \
        what has been completed. Effort is per day: 30-minute pomodoros, not tied to any goal or task.

        Time worked and pomodoros are the record of what the user really did. They are read-only.

        Start with get_overview. Before changing or deleting anything, read the goal with get_goal \
        so ids are current, and agree on plan changes with the user before writing them. A step, \
        milestone or goal can be completed only once everything under it is complete.
        """

    init(tools: KairosTools) {
        self.tools = tools
    }

    // Nil when the message needs no reply.
    func handle(_ body: Data) -> Data? {
        guard let message = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            return encode(error: -32700, "Parse error", id: NSNull())
        }
        // Notifications and responses carry no id or no method.
        guard let id = message["id"], let method = message["method"] as? String else { return nil }
        let params = message["params"] as? [String: Any] ?? [:]

        switch method {
        case "initialize":
            let requested = params["protocolVersion"] as? String ?? ""
            return encode(result: [
                "protocolVersion": Self.protocolVersions.contains(requested) ? requested : Self.protocolVersions[0],
                "capabilities": ["tools": [String: Any]()],
                "serverInfo": ["name": "kairos", "version": "1.0"],
                "instructions": Self.instructions
            ], id: id)
        case "ping":
            return encode(result: [:], id: id)
        case "tools/list":
            return encode(result: ["tools": tools.definitions], id: id)
        case "tools/call":
            let name = params["name"] as? String ?? ""
            let arguments = params["arguments"] as? [String: Any] ?? [:]
            guard tools.has(name) else {
                return encode(error: -32602, "Unknown tool: \(name)", id: id)
            }
            // A tool that fails is a result Claude can read and correct, not a
            // protocol error.
            do {
                let value = try tools.call(name, arguments)
                let json = try JSONSerialization.data(
                    withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
                return encode(result: [
                    "content": [["type": "text", "text": String(decoding: json, as: UTF8.self)]]
                ], id: id)
            } catch {
                return encode(result: [
                    "content": [["type": "text", "text": error.localizedDescription]],
                    "isError": true
                ], id: id)
            }
        default:
            return encode(error: -32601, "Method not found: \(method)", id: id)
        }
    }

    private func encode(result: [String: Any], id: Any) -> Data? {
        try? JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": id, "result": result])
    }

    private func encode(error code: Int, _ message: String, id: Any) -> Data? {
        try? JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0", "id": id, "error": ["code": code, "message": message]
        ])
    }
}
