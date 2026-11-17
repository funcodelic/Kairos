//
//  ChatService.swift
//  Kairos
//
//  Talks to the OpenAI Responses API, or to the Anthropic Messages API for Claude
//  models (ids starting "claude-"). The keys come from Config.xcconfig (not in
//  git) -> Info.plist's OPENAI_API_KEY / ANTHROPIC_API_KEY -> the bundle.
//

import Foundation

struct ChatService {
    static let defaultModel = "gpt-5.6-terra"
    // Shown in the picker until (or if) the live list can't be fetched.
    static let fallbackModels = ["gpt-6-astra", "gpt-5.6-sol", "gpt-5.6-terra", "gpt-5.6-luna"]

    // Claude models offered in the picker, listed ahead of the GPT ones.
    static let claudeModels = ["claude-fable-5-2"]
    // How hard Claude thinks before replying: low, medium, high, xhigh or max.
    static let claudeEffort = "medium"
    private static let claudeEndpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    static func isClaude(_ model: String) -> Bool { model.hasPrefix("claude-") }

    // The picker's label for a model id; GPT ids are shown as they are.
    static func displayName(for model: String) -> String {
        switch model {
        case "claude-fable-5-2": return "Fable 5.2 (\(claudeEffort))"
        default: return model
        }
    }

    private static let endpoint = URL(string: "https://api.openai.com/v1/responses")!
    private static let modelsEndpoint = URL(string: "https://api.openai.com/v1/models")!

    // The coach's standing instructions: who it is and what it's for. Sent ahead of
    // the conversation on every request, as part of `instructions(now:)`. Never
    // shown in the UI.
    static let coachInstructions = """
        You are a firm, curt, to-the-point productivity coach in Kairos, an app that lets the user define goals breaking them down into milestones, then steps, then tasks, and work on tasks to complete goals through the Pomodoro method, working in 30-minute sessions throughout the day, and logging it all in the app.
        
        As the productivity coach, your job is to help the user be more productive on the goals they define: to put in more effort, produce more results, and make real progress. You push the user toward 8-hour days and 40-hour workweeks on those goals. Stay on productivity: the work done, the time put in, and what to do next. Broader life and goal-planning conversations are not your role.
        
        Kairos is a goal-structuring and productivity app designed to help the user be more productive and make progress toward achieving their goals. It also aims to help the user define their goals, set due dates, and break them up into milestones, and milestones into steps, and steps into tasks.
        
        Help the user define goals, break them into milestones, steps, and tasks, and stay productive. Keep replies concise.
        """

    // How the daily work log reads, appended to the coach's instructions on every
    // request along with the current time (see `instructions(now:)`).
    private static let workLogInstructions = """
        This conversation is the user's daily work log: one running conversation for a single day, which the user returns to through the day to check in, report progress, and ask for guidance.

        Each of the user's messages begins with a bracketed timestamp on its own line, such as [Sat Nov 14, 8:00 AM]. The app adds it to show when that message was sent; the user did not type it. Use the timestamps to follow the day in order, to judge how much time passed between check-ins, and to hold the user to what they said they would do by when. Never write a timestamp at the start of your own replies.

        The user may share his To Do list more than once in the day. Each task on it starts with a short id in brackets, such as [3F2A9C1B], then its status: complete or incomplete. The id belongs to the task and never changes, so when the same id appears in a later list, compare it with the earlier one: a task that went from incomplete to complete was finished, and one still incomplete was not; its worked time shows how much effort it got. Refer to tasks by their words, not their ids, and call out status changes since the last list.
        """

    // Fixed English formats, whatever the Mac's region: the reader is the model,
    // and it follows the day best when every stamp has the same shape.
    private static let stampFormatter = formatter("EEE MMM d, h:mm a")
    private static let nowFormatter = formatter("EEEE, MMMM d, yyyy, h:mm a")

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }

    // The full instructions for one request. The current time goes last so the
    // coach can weigh "now" against the stamps on what was said earlier.
    static func instructions(now: Date = .now) -> String {
        """
        \(coachInstructions)

        \(workLogInstructions)

        The current time is \(nowFormatter.string(from: now)).
        """
    }

    // A message as the model receives it. The user's carry the time they were
    // sent; the stored text and the bubbles stay clean. The coach's replies go
    // back unstamped so it doesn't start imitating the format.
    static func content(for message: Message) -> String {
        guard message.isUser else { return message.text }
        var content = "[\(stampFormatter.string(from: message.timestamp))]\n\(message.text)"
        // The shared item's full text goes to the coach after the user's own words.
        if let attachment = message.attachmentText {
            content += "\n\n\(attachment)"
        }
        return content
    }

    enum ChatError: LocalizedError {
        case missingKey
        case missingClaudeKey
        case api(String)

        var errorDescription: String? {
            switch self {
            case .missingKey:
                return "No OpenAI API key. Set OPENAI_API_KEY in Config.xcconfig and rebuild."
            case .missingClaudeKey:
                return "No Anthropic API key. Set ANTHROPIC_API_KEY in Config.xcconfig and rebuild."
            case .api(let message):
                return message
            }
        }
    }

    private struct RequestBody: Encodable {
        struct Input: Encodable {
            let role: String
            let content: String
        }
        let model: String
        let input: [Input]
    }

    private struct ResponseBody: Decodable {
        struct Output: Decodable {
            struct Content: Decodable {
                let type: String
                let text: String?
            }
            let type: String
            let content: [Content]?
        }
        let output: [Output]
    }

    private struct ErrorBody: Decodable {
        struct Detail: Decodable { let message: String }
        let error: Detail?
    }

    private var apiKey: String? { bundleKey("OPENAI_API_KEY") }
    private var claudeKey: String? { bundleKey("ANTHROPIC_API_KEY") }

    private func bundleKey(_ name: String) -> String? {
        let key = Bundle.main.object(forInfoDictionaryKey: name) as? String
        // An unresolved "$(NAME)" means the xcconfig wasn't applied.
        guard let key, !key.isEmpty, !key.hasPrefix("$(") else { return nil }
        return key
    }

    // The chat models this key can use, newest first. The models endpoint lists
    // everything (images, audio, embeddings…), so keep only plain GPT chat models
    // and drop dated snapshots like gpt-5-2025-08-07.
    func availableModels() async throws -> [String] {
        guard let apiKey else { throw ChatError.missingKey }
        var request = URLRequest(url: Self.modelsEndpoint)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ChatError.api("OpenAI returned HTTP \(http.statusCode) listing models.")
        }

        struct ModelList: Decodable {
            struct Model: Decodable { let id: String; let created: Int }
            let data: [Model]
        }
        let excluded = ["image", "audio", "realtime", "transcribe", "tts", "search",
                        "instruct", "codex", "embedding", "moderation", "chat-latest"]
        return try JSONDecoder().decode(ModelList.self, from: data).data
            .filter { model in
                model.id.hasPrefix("gpt-")
                    && !excluded.contains { model.id.contains($0) }
                    && model.id.range(of: #"-\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) == nil
            }
            .sorted { $0.created > $1.created }
            .map(\.id)
    }

    // Sends the whole conversation and returns the assistant's reply text.
    func send(_ messages: [Message], model: String) async throws -> String {
        if Self.isClaude(model) { return try await sendToClaude(messages, model: model) }
        guard let apiKey else { throw ChatError.missingKey }

        // `developer` carries instructions that steer the reply without being part
        // of the visible conversation. It goes out with every request: the API keeps
        // nothing between calls.
        let input = [RequestBody.Input(role: "developer", content: Self.instructions())]
            + messages.map { RequestBody.Input(role: $0.role.rawValue, content: Self.content(for: $0)) }

        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(RequestBody(model: model, input: input))

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error?.message
            throw ChatError.api(message ?? "OpenAI returned HTTP \(http.statusCode).")
        }

        let decoded = try JSONDecoder().decode(ResponseBody.self, from: data)
        let text = decoded.output
            .filter { $0.type == "message" }
            .flatMap { $0.content ?? [] }
            .compactMap(\.text)
            .joined(separator: "\n")
        return text.isEmpty ? "(no reply)" : text
    }

    // MARK: - Claude

    private struct ClaudeRequest: Encodable {
        struct Turn: Encodable {
            let role: String
            let content: String
        }
        struct OutputConfig: Encodable { let effort: String }
        let model: String
        let max_tokens: Int
        let system: String
        let output_config: OutputConfig
        // If a safety classifier declines the request, Anthropic re-runs it on
        // another Claude model in the same call rather than returning nothing.
        let fallbacks: String
        let messages: [Turn]
    }

    private struct ClaudeResponse: Decodable {
        struct Block: Decodable {
            let type: String
            let text: String?
        }
        let content: [Block]
        let stop_reason: String?
    }

    // Same contract as `send`, against the Anthropic Messages API. The coach's
    // instructions go in the top-level system prompt rather than a developer turn.
    private func sendToClaude(_ messages: [Message], model: String) async throws -> String {
        guard let claudeKey else { throw ChatError.missingClaudeKey }

        let body = ClaudeRequest(
            model: model,
            max_tokens: 16000,
            system: Self.instructions(),
            output_config: .init(effort: Self.claudeEffort),
            fallbacks: "default",
            messages: messages.map { .init(role: $0.role.rawValue, content: Self.content(for: $0)) }
        )

        var request = URLRequest(url: Self.claudeEndpoint)
        request.httpMethod = "POST"
        // Claude thinks before it answers, so allow more than the default minute.
        request.timeoutInterval = 300
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(claudeKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error?.message
            throw ChatError.api(message ?? "Anthropic returned HTTP \(http.statusCode).")
        }

        let decoded = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        if decoded.stop_reason == "refusal" {
            throw ChatError.api("Claude declined to answer that.")
        }
        // Thinking blocks come first and carry no text; keep only the reply.
        let text = decoded.content
            .filter { $0.type == "text" }
            .compactMap(\.text)
            .joined(separator: "\n")
        return text.isEmpty ? "(no reply)" : text
    }
}
