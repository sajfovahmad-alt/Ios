import Foundation

enum LocalNLU {
    static func learnedPhrases() -> [LearnedPhrase] {
        guard let data = UserDefaults.standard.string(forKey: "learnedPhrases")?.data(using: .utf8),
              let phrases = try? JSONDecoder().decode([LearnedPhrase].self, from: data) else { return [] }
        return phrases
    }

    static func saveLearnedPhrases(_ phrases: [LearnedPhrase]) {
        guard let data = try? JSONEncoder().encode(phrases) else { return }
        UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: "learnedPhrases")
    }

    static func answer(to message: String, memory: String, language: String) -> String {
        let query = normalize(message)
        guard !query.isEmpty else { return localized("Напишите вопрос, и я постараюсь помочь.", "Send a question and I’ll do my best to help.", language) }

        if let learned = learnedPhrases()
            .map({ ($0, similarity(query, normalize($0.phrase))) })
            .filter({ $0.1 >= 0.55 })
            .max(by: { $0.1 < $1.1 }) {
            return learned.0.response
        }

        if matches(query, #"\b(привет|здравствуй|здравствуйте|добрый день|доброе утро|добрый вечер|hello|hi|hey)\b"#) {
            return localized("Привет! Я Бубен, локальный помощник. Могу отвечать на вопросы из сохранённой памяти и изученных фраз.", "Hi! I’m Buben, your offline assistant. I can answer using saved memories and learned phrases.", language)
        }
        if matches(query, #"\b(спасибо|благодарю|thanks|thank you)\b"#) {
            return localized("Пожалуйста! Если хотите, я могу запомнить полезный ответ в настройках → Память.", "You’re welcome! You can teach me a useful answer in Settings → Memory.", language)
        }
        if matches(query, #"\b(кто ты|что ты умеешь|помощь|help|who are you|what can you do)\b"#) {
            return localized("Я работаю офлайн: отвечаю на приветствия и простые вопросы, использую записи из раздела «Память» и точные фразы, которым вы меня научили. Для остальных запросов добавьте ответ в «Память» или выберите API-режим.", "I work offline: I handle greetings and simple questions, use entries from Memory, and answer phrases you’ve taught me. For other questions, add a response in Memory or choose an API mode.", language)
        }
        if matches(query, #"\b(пока|до свидания|bye|goodbye)\b"#) {
            return localized("До встречи! Ваши записи и изученные фразы останутся доступны офлайн.", "See you! Your memories and learned phrases will remain available offline.", language)
        }

        let memoryLines = memory
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let relevant = memoryLines
            .map({ ($0, similarity(query, normalize($0))) })
            .filter({ $0.1 >= 0.22 && sharedWordCount(query, normalize($0.0)) >= 1 })
            .max(by: { $0.1 < $1.1 }) {
            return localized("Нашёл подходящую запись в вашей памяти:\n\(relevant.0)", "I found a relevant entry in your memory:\n\(relevant.0)", language)
        }

        if matches(query, #"\b(который час|сколько времени|what time is it|current time)\b"#) {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: language == "en" ? "en_US" : "ru_RU")
            formatter.timeStyle = .short
            return localized("Сейчас \(formatter.string(from: Date())).", "It’s \(formatter.string(from: Date())).", language)
        }

        return localized("Я работаю без сети и не могу выполнить этот запрос без подходящей записи. Добавьте вопрос и ответ в настройках → Память, либо переключитесь на прямой API или Сервер Buben.", "I’m offline and don’t have a matching saved answer for this request. Add a question and answer in Settings → Memory, or switch to Direct API or Buben Server.", language)
    }

    private static func localized(_ russian: String, _ english: String, _ language: String) -> String {
        language == "en" ? english : russian
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s]"#, with: " ", options: .regularExpression)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static func words(_ text: String) -> Set<String> {
        Set(normalize(text).split(separator: " ").map(String.init).filter { $0.count > 2 })
    }

    private static func sharedWordCount(_ first: String, _ second: String) -> Int {
        words(first).intersection(words(second)).count
    }

    private static func similarity(_ first: String, _ second: String) -> Double {
        if first == second { return 1 }
        let a = words(first)
        let b = words(second)
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        return Double(a.intersection(b).count) / Double(a.union(b).count)
    }
}
