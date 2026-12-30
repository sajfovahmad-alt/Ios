import Foundation
enum BotModel: String, Codable, CaseIterable, Identifiable {
    case man, code, human, base, bunny
    var id: String { rawValue }
    var title: String {
        switch self {
        case .man: L("Buben Man")
        case .code: L("Buben Code")
        case .human: L("Buben Human")
        case .base: L("Buben Bot")
        case .bunny: L("Bunny Codex")
        }
    }
    var note: String {
        switch self {
        case .base: L("Подскажет, как пользоваться Buben")
        case .human: L("Живое общение и ролевая игра")
        case .man: L("Общение, анализ, тексты и программирование")
        case .bunny: L("Для сложных задач")
        case .code: L("Пишет, исправляет и разбирает код")
        }
    }
    var locked: Bool { [.bunny, .base, .man].contains(self) }
}
struct Message: Codable, Identifiable { var id = UUID(); var mine: Bool; var text: String; var rating: Int? = nil }
struct LearnedPhrase: Codable, Identifiable {
    var id = UUID()
    var phrase: String
    var response: String
}
struct Chat: Codable, Identifiable {
    var id = UUID(); var model: BotModel; var messages: [Message] = []; var pinned = false; var name: String? = nil
    var title: String { name ?? String((messages.first?.text ?? L("Новый чат")).prefix(40)) }
}
