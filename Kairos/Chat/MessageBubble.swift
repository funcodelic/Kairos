//
//  MessageBubble.swift
//  Kairos
//

import SwiftUI

// The dark blue shared by the user's message bubbles and the send button.
extension Color {
    static let chatBlue = Color(red: 0.05, green: 0.20, blue: 0.48)
}

struct MessageBubble: View {
    let message: Message

    var body: some View {
        if message.isUser {
            Text(message.text)
                .font(.system(size: 26))
                .lineSpacing(1)   // ≈1.2× the 26pt font size
                .textSelection(.enabled)
                .padding(.vertical, 10)
                .padding(.horizontal, 16)
                .foregroundStyle(.white)
                .background(Color.chatBlue,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 60)
                .padding(.vertical, 12)   // extra gap above and below your message
        } else {
            Text(message.text)
                .font(.system(size: 26))
                .lineSpacing(1)   // ≈1.2× the 26pt font size
                .textSelection(.enabled)
                .foregroundStyle(message.isError ? Color.red : Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 60)
        }
    }
}
