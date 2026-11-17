//
//  PromptBar.swift
//  Kairos
//

import SwiftUI

struct PromptBar: View {
    @Binding var text: String
    var isDisabled = false
    var onSend: () -> Void

    @FocusState private var isFocused: Bool

    private var canSend: Bool {
        !isDisabled && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // Return sends; Shift-Return would need an AppKit workaround, so
            // newlines are left out for now.
            TextField("Tell me what you're working toward…", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 26))
                .lineSpacing(1)
                .lineLimit(1...6)
                .focused($isFocused)
                .onSubmit(send)
                .padding(.vertical, 10)
                .padding(.horizontal, 16)

            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(canSend ? Color.chatBlue : Color.gray.opacity(0.5),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .padding(.trailing, 8)
            .padding(.bottom, 8)
        }
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture { isFocused = true }
        .onAppear { isFocused = true }
    }

    private func send() {
        guard canSend else { return }
        onSend()
    }
}
