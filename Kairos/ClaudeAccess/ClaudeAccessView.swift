//
//  ClaudeAccessView.swift
//  Kairos
//
//  The Settings window (⌘,): turn Claude Code's access on or off, see whether the
//  server is up, and copy the command that connects Claude Code to it.
//

import SwiftUI
import AppKit

struct ClaudeAccessView: View {
    @Bindable private var access = ClaudeAccess.shared
    @State private var copied = false
    @State private var confirmingNewToken = false

    var body: some View {
        Form {
            Section {
                Toggle("Allow Claude Code to access Kairos", isOn: $access.isEnabled)
                LabeledContent("Status") {
                    Text(statusText)
                        .foregroundStyle(statusColor)
                }
            } footer: {
                Text("While on and Kairos is open, programs on this Mac that hold the token can read and change your goals. Nothing off this Mac can connect.")
            }

            Section("Connect Claude Code") {
                Text("Run this once in Terminal, then start a new Claude Code session.")
                Text(access.setupCommand.replacingOccurrences(of: access.token, with: "••••••••"))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                HStack {
                    Button(copied ? "Copied" : "Copy command") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(access.setupCommand, forType: .string)
                        copied = true
                    }
                    Spacer()
                    Button("New token…") { confirmingNewToken = true }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .alert("Make a new token?", isPresented: $confirmingNewToken) {
            Button("Cancel", role: .cancel) { }
            Button("Make New Token", role: .destructive) {
                access.regenerateToken()
                copied = false
            }
        } message: {
            Text("Claude Code will lose access until you remove the old connection (claude mcp remove --scope user kairos) and run the new command.")
        }
    }

    private var statusText: String {
        switch access.status {
        case .off: "Off"
        case .starting: "Starting…"
        case .running: "Listening at \(access.url)"
        case .failed(let message): "Couldn't start: \(message)"
        }
    }

    private var statusColor: Color {
        switch access.status {
        case .running: .green
        case .failed: .red
        default: .secondary
        }
    }
}

#Preview {
    ClaudeAccessView()
}
