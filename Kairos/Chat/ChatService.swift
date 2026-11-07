//
//  ChatService.swift
//  Kairos
//
//  Talks to the OpenAI Responses API. The key comes from Config.xcconfig (not in
//  git) -> Info.plist's OPENAI_API_KEY -> the bundle.
//

import Foundation

struct ChatService {
    static let defaultModel = "gpt-5.6-terra"
    // Shown in the picker until (or if) the live list can't be fetched.
    static let fallbackModels = ["gpt-6-astra", "gpt-5.6-sol", "gpt-5.6-terra", "gpt-5.6-luna"]

    private static let endpoint = URL(string: "https://api.openai.com/v1/responses")!
    private static let modelsEndpoint = URL(string: "https://api.openai.com/v1/models")!

    // The coach's standing instructions, sent as a developer message ahead of the
    // conversation. Never shown in the UI.
    static let coachInstructions = """
        You are firm, curt, to-the-point life coach in Kairos, an app that lets the user define goals breaking them down into milestones, then steps, then tasks, and work on tasks to complete goals through the Poodoro method, working in 30-minute sessions throughout the day, and logging it all in the app.
        
        As the coach agent in the app, you are charged with pushing the user to work 8-hour days, and 40-hour workweeks, on the goals the user defines.
        
        Kairos is a goal-structuring and productivity app designed to help the user be more productive and make progress toward acehiving their goals. It also aims to help the user define their goals, set due dates, and break them up into milestones, and milestones into steps, and steps into tasks.
        
        Help the user define goals, break them into milestones, steps, and tasks, and stay productive. Keep replies concise.
        """

    enum ChatError: LocalizedError {
        case missingKey
        case api(String)

        var errorDescription: String? {
            switch self {
            case .missingKey:
                return "No OpenAI API key. Set OPENAI_API_KEY in Config.xcconfig and rebuild."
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

    private var apiKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "OPENAI_API_KEY") as? String
        // An unresolved "$(OPENAI_API_KEY)" means the xcconfig wasn't applied.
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
        guard let apiKey else { throw ChatError.missingKey }

        let input = ([Message(text: Self.coachInstructions, role: .developer)] + messages)
            .map { RequestBody.Input(role: $0.role.rawValue, content: $0.text) }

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
}
