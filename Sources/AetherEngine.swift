import SwiftUI
import Combine
import AVFoundation
import UserNotifications

@MainActor final class AetherEngine: ObservableObject {
    @Published var chats: [Chat] = [] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(chats), forKey: "chats") }
    }
    @Published var current = Chat(model: .human)
    @Published var busy = false

    private let voice = AVSpeechSynthesizer()
    private var task: Task<Void, Never>?

    init() {
        if let data = UserDefaults.standard.data(forKey: "chats"),
           let savedChats = try? JSONDecoder().decode([Chat].self, from: data) {
            chats = savedChats
        }
    }

    func newChat(_ model: BotModel? = nil) {
        stop()
        current = Chat(model: model ?? current.model)
    }

    func stop() {
        task?.cancel()
        busy = false
    }

    func speak(_ text: String) {
        voice.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: UserDefaults.standard.string(forKey: "lang") == "en" ? "en-US" : "ru-RU")
        voice.speak(utterance)
    }

    private func save(_ chat: Chat) {
        if let index = chats.firstIndex(where: { $0.id == chat.id }) {
            chats[index] = chat
        } else {
            chats.insert(chat, at: 0)
        }
        if current.id == chat.id { current = chat }
    }

    func send(_ text: String, image: String?, file: String?) {
        var chat = current
        chat.messages.append(Message(mine: true, text: text))
        save(chat)
        busy = true
        task = Task {
            let reply: String
            do {
                reply = try await answer(chat, text, image, file)
            } catch is CancellationError {
                return
            } catch {
                reply = "\(L("Ошибка")): \(error.localizedDescription)"
            }
            guard !Task.isCancelled else { return }
            var completed = chats.first { $0.id == chat.id } ?? chat
            completed.messages.append(Message(mine: false, text: reply))
            save(completed)
            busy = false

            if UserDefaults.standard.bool(forKey: "autoVoice") { speak(reply) }
            if UserDefaults.standard.bool(forKey: "notify"),
               UIApplication.shared.applicationState != .active {
                let notification = UNMutableNotificationContent()
                notification.title = "Buben"
                notification.body = String(reply.prefix(120))
                try? await UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: UUID().uuidString, content: notification, trigger: nil)
                )
            }
        }
    }

    private func answer(_ chat: Chat, _ prompt: String, _ image: String?, _ file: String?) async throws -> String {
        let defaults = UserDefaults.standard
        let language = defaults.string(forKey: "lang") ?? "ru"
        switch defaults.string(forKey: "engineMode") ?? "local" {
        case "direct":
            return try await directAPIAnswer(chat, prompt, image, language: language)
        case "server":
            return try await serverAnswer(chat, prompt, image, file, language: language)
        default:
            return LocalNLU.answer(
                to: prompt,
                memory: defaults.string(forKey: "memory") ?? "",
                language: language
            )
        }
    }

    private func directAPIAnswer(
        _ chat: Chat,
        _ prompt: String,
        _ image: String?,
        language: String
    ) async throws -> String {
        let defaults = UserDefaults.standard
        guard let apiKey = try CredentialStore.value(for: "apiKey"),
              !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw EngineError.configuration(L("Укажите API Key в настройках."))
        }
        guard let model = defaults.string(forKey: "apiModel"), !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw EngineError.configuration(L("Укажите модель API в настройках."))
        }
        let url = try endpoint(base: defaults.string(forKey: "apiBaseURL") ?? "", path: "/v1/chat/completions")
        let memory = defaults.string(forKey: "memory") ?? ""
        let systemPrompt = [
            language == "en" ? "You are Buben, a helpful assistant. Reply in English." : "Ты Бубен, полезный помощник. Отвечай на русском языке.",
            memory.isEmpty ? "" : "\(L("Память пользователя")):\n\(memory)",
            defaults.string(forKey: "custom") ?? ""
        ].filter { !$0.isEmpty }.joined(separator: "\n\n")

        var messages: [[String: Any]] = [["role": "system", "content": systemPrompt]]
        let history = Array(chat.messages.suffix(20))
        for (index, message) in history.enumerated() {
            let role = message.mine ? "user" : "assistant"
            if message.mine, index == history.count - 1, let image {
                messages.append([
                    "role": role,
                    "content": [
                        ["type": "text", "text": prompt],
                        ["type": "image_url", "image_url": ["url": image]]
                    ]
                ])
            } else {
                messages.append(["role": role, "content": message.text])
            }
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "messages": messages
        ])
        return try await perform(request, answerKey: "choices", direct: true)
    }

    private func serverAnswer(
        _ chat: Chat,
        _ prompt: String,
        _ image: String?,
        _ file: String?,
        language: String
    ) async throws -> String {
        let defaults = UserDefaults.standard
        let url = try endpoint(base: defaults.string(forKey: "server") ?? "", path: "/api/chat")
        var body: [String: Any] = [
            "chat_id": chat.id.uuidString,
            "message": prompt,
            "mode": chat.model.rawValue,
            "language": language,
            "effort": defaults.string(forKey: "effort") ?? "high",
            "generation_id": UUID().uuidString,
            "regenerate": false
        ]
        body["persona"] = [
            "style": defaults.string(forKey: "style") ?? "Дружелюбный",
            "traits": defaults.string(forKey: "traits") ?? "",
            "custom": defaults.string(forKey: "custom") ?? ""
        ]
        body["memory"] = defaults.string(forKey: "memory") ?? ""
        if let image { body["image_data_url"] = image }
        if let file { body["attachment_filename"] = file }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = try CredentialStore.value(for: "serverToken"), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let initData = try CredentialStore.value(for: "telegramInitData"), !initData.isEmpty {
            request.setValue(initData, forHTTPHeaderField: "X-Telegram-Init-Data")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await perform(request, answerKey: "answer", direct: false)
    }

    private func endpoint(base: String, path: String) throws -> URL {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw EngineError.configuration(L("Укажите Base URL в настройках."))
        }
        let baseURL = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let fullURL: String
        if baseURL.hasSuffix(path) {
            fullURL = baseURL
        } else if path == "/v1/chat/completions", baseURL.lowercased().hasSuffix("/v1") {
            fullURL = baseURL + "/chat/completions"
        } else {
            fullURL = baseURL + path
        }
        guard let url = URL(string: fullURL), let scheme = url.scheme, ["https", "http"].contains(scheme), url.host != nil else {
            throw EngineError.configuration(L("Проверьте Base URL в настройках."))
        }
        return url
    }

    private func perform(_ request: URLRequest, answerKey: String, direct: Bool) async throws -> String {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw EngineError.response(L("Некорректный ответ сервера"))
        }
        let decoded: Any?
        do {
            decoded = try JSONSerialization.jsonObject(with: data)
        } catch {
            decoded = nil
        }
        let json = decoded as? [String: Any]
        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = (json?["error"] as? String)
                ?? ((json?["error"] as? [String: Any])?["message"] as? String)
                ?? String(decoding: data.prefix(500), as: UTF8.self)
            throw EngineError.http(httpResponse.statusCode, message)
        }
        guard let json else {
            throw EngineError.response(L("Некорректный ответ сервера"))
        }
        if direct {
            let choices = json["choices"] as? [[String: Any]]
            let message = choices?.first?["message"] as? [String: Any]
            if let text = message?["content"] as? String, !text.isEmpty { return text }
            if let parts = message?["content"] as? [[String: Any]] {
                let text = parts.compactMap { $0["text"] as? String }.joined()
                if !text.isEmpty { return text }
            }
        } else if let text = json[answerKey] as? String, !text.isEmpty {
            return text
        } else if let error = json["error"] as? String, !error.isEmpty {
            throw EngineError.response(error)
        }
        throw EngineError.response(L("Некорректный ответ сервера"))
    }
}

private enum EngineError: LocalizedError {
    case configuration(String)
    case response(String)
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .configuration(let message), .response(let message):
            message
        case .http(let status, let message):
            "\(L("Ошибка сервера")) \(status): \(message)"
        }
    }
}
