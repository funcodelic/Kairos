//
//  Message.swift
//  Kairos
//
//  One turn in a day's work log: something the user said, or the coach's reply.
//  Stored, so the log can be reopened and added to later.
//

import Foundation
import SwiftData

@Model
final class Message {
    // Maps to the role the chat APIs expect.
    enum Role: String {
        case user
        case assistant
    }

    var text: String = ""
    // SwiftData and enums: the raw string is what's persisted; `role` is the typed view.
    var roleRaw: String = Role.user.rawValue
    // When it was said. Also the order of the log: SwiftData doesn't keep a
    // relationship's array in order, so the log sorts by this.
    var timestamp: Date = Date.now
    var log: DailyWorkLog?

    // A shared item (so far, the To Do list) attached to the message. Two faces:
    // the title is what the bubble shows as a chip; the text is what the coach
    // receives, frozen when the message was sent. Both nil when nothing is shared.
    var attachmentTitle: String?
    var attachmentText: String?

    var role: Role { Role(rawValue: roleRaw) ?? .user }
    var isUser: Bool { role == .user }

    init(text: String, role: Role, timestamp: Date = .now,
         attachmentTitle: String? = nil, attachmentText: String? = nil) {
        self.text = text
        self.attachmentTitle = attachmentTitle
        self.attachmentText = attachmentText
        self.roleRaw = role.rawValue
        self.timestamp = timestamp
    }
}
