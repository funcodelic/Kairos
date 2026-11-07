//
//  Message.swift
//  Kairos
//

import Foundation

struct Message: Identifiable {
    // Maps to the role the Responses API expects. `developer` carries instructions
    // that steer the reply without being part of the visible conversation.
    enum Role: String {
        case developer
        case user
        case assistant
    }

    let id = UUID()
    let text: String
    let role: Role
    // Failures shown inline in the chat; excluded from what's sent to the API.
    var isError = false

    var isUser: Bool { role == .user }
}
