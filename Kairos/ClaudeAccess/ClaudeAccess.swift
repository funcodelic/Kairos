//
//  ClaudeAccess.swift
//  Kairos
//
//  Lets Claude Code read and configure the app's data while the app is running.
//  Kairos serves MCP (Model Context Protocol) over HTTP on this Mac only:
//
//    Claude Code → LocalHTTPServer → MCPHandler → KairosTools → SwiftData
//
//  This file is the switch: whether the server is on, its port and token, and its
//  status. It is off until turned on in Settings (⌘,).
//

import Foundation
import Observation
import SwiftData

@Observable
final class ClaudeAccess {
    static let shared = ClaudeAccess()

    enum Status: Equatable {
        case off
        case starting
        case running
        case failed(String)
    }

    static let defaultPort = 8765

    private enum Key {
        static let enabled = "ClaudeAccess.enabled"
        static let port = "ClaudeAccess.port"
        static let token = "ClaudeAccess.token"
    }

    private(set) var status: Status = .off
    private(set) var token: String
    let port: Int

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Key.enabled)
            isEnabled ? start() : stop()
        }
    }

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var server: LocalHTTPServer?

    private init() {
        let defaults = UserDefaults.standard
        isEnabled = defaults.bool(forKey: Key.enabled)
        let savedPort = defaults.integer(forKey: Key.port)
        port = (1...65535).contains(savedPort) ? savedPort : Self.defaultPort
        if let saved = defaults.string(forKey: Key.token), !saved.isEmpty {
            token = saved
        } else {
            token = Self.makeToken()
            defaults.set(token, forKey: Key.token)
        }
    }

    var url: String { "http://127.0.0.1:\(port)/mcp" }

    // What to run once in a terminal so every Claude Code session can reach the app.
    var setupCommand: String {
        "claude mcp add --scope user --transport http kairos \(url) "
            + "--header \"Authorization: Bearer \(token)\""
    }

    // Called once at launch with the app's container.
    func configure(container: ModelContainer) {
        self.container = container
        if isEnabled { start() }
    }

    // Shuts out anything holding the old token. The setup command must be run again.
    func regenerateToken() {
        token = Self.makeToken()
        UserDefaults.standard.set(token, forKey: Key.token)
        if isEnabled {
            stop()
            start()
        }
    }

    private func start() {
        guard let container, server == nil else { return }
        status = .starting
        let handler = MCPHandler(tools: KairosTools(context: container.mainContext))
        let server = LocalHTTPServer(port: port, token: token) { body in
            handler.handle(body)
        }
        server.onStateChange = { [weak self, weak server] state in
            // A server that has since been replaced has nothing to report.
            guard let self, let server, self.server === server else { return }
            switch state {
            case .ready:
                self.status = .running
            case .failed(let message):
                self.status = .failed(message)
                self.server = nil
                server.stop()
            }
        }
        self.server = server
        do {
            try server.start()
        } catch {
            status = .failed(error.localizedDescription)
            self.server = nil
        }
    }

    private func stop() {
        server?.stop()
        server = nil
        status = .off
    }

    private static func makeToken() -> String {
        var generator = SystemRandomNumberGenerator()
        return (0..<32)
            .map { _ in String(format: "%02x", UInt8.random(in: .min ... .max, using: &generator)) }
            .joined()
    }
}
