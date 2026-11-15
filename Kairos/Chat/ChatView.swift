//
//  ChatView.swift
//  Kairos
//
//  One day's work log: the conversation with the coach, shown in the detail column
//  when a day is selected in the work log list. Every message is saved to the log
//  as it's said, so reopening the day and typing just carries the conversation on.
//

import SwiftUI
import SwiftData

struct ChatView: View {
    let log: DailyWorkLog
    @Environment(\.modelContext) private var modelContext

    @State private var draft = ""
    @State private var isAwaitingReply = false
    // The last send's failure, shown inline in red until the next send. Not saved,
    // and never sent to the API.
    @State private var failure: String?
    // The chosen model, remembered between launches.
    @AppStorage("chatModel") private var model = ChatService.defaultModel
    @State private var availableModels = ChatService.claudeModels + ChatService.fallbackModels

    // Whether finished replies are read aloud. Off until the speaker button is pressed.
    @State private var speaksReplies = false
    @State private var speaker = Speaker()

    private let service = ChatService()
    private let pendingID = "pending"
    private let failureID = "failure"

    private var messages: [Message] { log.orderedMessages }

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
                        if let failure {
                            Text(failure)
                                .font(.system(size: 26))
                                .textSelection(.enabled)
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.trailing, 60)
                                .id(failureID)
                        }
                    }
                    .padding(16)
                }
                // A reopened log starts at its latest message, not its first.
                .onAppear {
                    if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
                .onChange(of: messages.count) { scrollToBottom(proxy) }
                .onChange(of: failure) { scrollToBottom(proxy) }
                .onChange(of: isAwaitingReply) { scrollToBottom(proxy) }
            }

            PromptBar(text: $draft, isDisabled: isAwaitingReply, onSend: send)
                .padding(16)
        }
        .navigationTitle(log.title)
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
            } else if failure != nil {
                proxy.scrollTo(failureID, anchor: .bottom)
            } else if let last = messages.last {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    private func send() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isAwaitingReply else { return }

        // Saved straight away, so each message has a stable id and nothing is lost
        // if the app closes mid-reply.
        log.messages.append(Message(text: trimmed, role: .user))
        try? modelContext.save()
        draft = ""
        failure = nil
        isAwaitingReply = true

        // The whole day so far goes out with every message; that is the coach's
        // memory. The reply lands in this log even if another day is selected
        // before it arrives.
        let log = log
        let history = log.orderedMessages
        Task {
            do {
                let reply = try await service.send(history, model: model)
                log.messages.append(Message(text: reply, role: .assistant))
                try? modelContext.save()
                if speaksReplies { speaker.speak(reply) }
            } catch {
                failure = error.localizedDescription
            }
            isAwaitingReply = false
        }
    }
}

#Preview {
    let container = try! ModelContainer(
        for: DailyWorkLog.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let log = DailyWorkLog()
    container.mainContext.insert(log)
    return ChatView(log: log)
        .modelContainer(container)
}
