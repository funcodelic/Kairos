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
    @State private var showingAttachment = false

    // The light blue of a tappable phrase: legible on the bubble's dark blue.
    private static let linkColor = Color(red: 0.55, green: 0.78, blue: 1.0)

    // The user's words, with the shared item's title (a phrase inside them, such as
    // "to do list") made a link. Tapping it shows what the coach was sent.
    private var userText: AttributedString {
        var text = AttributedString(message.text)
        if let title = message.attachmentTitle,
           message.attachmentText != nil,
           let range = text.range(of: title) {
            text[range].link = URL(string: "kairos://attachment")
            text[range].foregroundColor = Self.linkColor
            text[range].underlineStyle = .single
        }
        return text
    }

    var body: some View {
        if message.isUser {
            Text(userText)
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
                .environment(\.openURL, OpenURLAction { _ in
                    showingAttachment = true
                    return .handled
                })
                .sheet(isPresented: $showingAttachment) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(message.attachmentTitle?.capitalized ?? "Shared")
                                .font(.title2.bold())
                            Spacer()
                            Button("Done") { showingAttachment = false }
                                .keyboardShortcut(.defaultAction)
                        }
                        ScrollView {
                            Text(message.attachmentText ?? "")
                                .font(.system(size: 15, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(20)
                    .frame(width: 600, height: 420)
                }
        } else {
            Text(message.text)
                .font(.system(size: 26))
                .lineSpacing(1)   // ≈1.2× the 26pt font size
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 60)
        }
    }
}
