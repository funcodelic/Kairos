//
//  ChatView.swift
//  Kairos
//
//  The life-coach conversation, shown in the detail column when the brain button
//  in the Goals list's bottom bar is on. History lives only in memory for now.
//

import SwiftUI

struct ChatView: View {
    @State private var messages: [Message] = []
    @State private var draft = ""
    @State private var isAwaitingReply = false
    // The chosen model, remembered between launches.
    @AppStorage("chatModel") private var model = ChatService.defaultModel
    @State private var availableModels = ChatService.claudeModels + ChatService.fallbackModels

    // Whether finished replies are read aloud. Off until the speaker button is pressed.
    @State private var speaksReplies = false
    @State private var speaker = Speaker()

    private let service = ChatService()
    private let pendingID = "pending"

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if messages.isEmpty {
                            ContentUnavailableView(
                                "Coach",
                                systemImage: "brain",
                                description: Text("Tell me what you're working toward.")
                            )
                            .padding(.top, 80)
                        }
                        ForEach(messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }
                        if isAwaitingReply {
                            ProgressView()
                                .controlSize(.small)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(pendingID)
                        }
                    }
                    .padding(16)
                }
                .onChange(of: messages.count) { scrollToBottom(proxy) }
                .onChange(of: isAwaitingReply) { scrollToBottom(proxy) }
            }

            PromptBar(text: $draft, isDisabled: isAwaitingReply, onSend: send)
                .padding(16)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Picker("Model", selection: $model) {
                    ForEach(modelChoices, id: \.self) {
                        Text(ChatService.displayName(for: $0)).tag($0)
                    }
                }
                .pickerStyle(.menu)
                .help("Choose the model")
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    speaksReplies.toggle()
                    if !speaksReplies { speaker.stop() }
                } label: {
                    Image(systemName: speaksReplies ? "speaker.wave.2.fill" : "speaker.wave.2")
                        .foregroundStyle(speaksReplies ? Color.chatBlue : Color.secondary)
                }
                .help(speaksReplies ? "Stop speaking replies" : "Speak replies aloud")
            }
        }
        .task {
            if let fetched = try? await service.availableModels(), !fetched.isEmpty {
                availableModels = ChatService.claudeModels + fetched
            }
        }
    }

    // The list always includes the current choice, even if it's not in the fetched list.
    private var modelChoices: [String] {
        availableModels.contains(model) ? availableModels : [model] + availableModels
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.25)) {
            if isAwaitingReply {
                proxy.scrollTo(pendingID, anchor: .bottom)
            } else if let last = messages.last {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    private func send() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isAwaitingReply else { return }

        messages.append(Message(text: trimmed, role: .user))
        draft = ""
        isAwaitingReply = true

        // Errors are shown inline but kept out of the history sent to the API.
        let history = messages.filter { !$0.isError }
        Task {
            do {
                let reply = try await service.send(history, model: model)
                messages.append(Message(text: reply, role: .assistant))
                if speaksReplies { speaker.speak(reply) }
            } catch {
                var failure = Message(text: error.localizedDescription, role: .assistant)
                failure.isError = true
                messages.append(failure)
            }
            isAwaitingReply = false
        }
    }
}

#Preview {
    ChatView()
}
