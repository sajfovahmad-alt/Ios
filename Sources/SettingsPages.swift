import SwiftUI
import UserNotifications
struct MoreSettings: View {
    @AppStorage("lang") private var lang = "ru"
    var body: some View {
        Section {
            Picker(L("Язык / Language"), selection: $lang) { Text(L("Русский")).tag("ru"); Text(L("English")).tag("en") }
            NavigationLink(L("Внешний вид")) { LookPage() }
            NavigationLink(L("Память")) { MemoryPage() }
            NavigationLink(L("Уведомления")) { NotifyPage() }
            NavigationLink(L("Управление данными")) { DataPage() }
            NavigationLink(L("О приложении")) { Form { Logo(); Text("Buben 1.1.7.0 / 1.1.10") } }
            NavigationLink(L("Помощь и обратная связь")) { HelpPage() }
            NavigationLink(L("Тестовые экраны")) { StatusTestPage() }
            NavigationLink(L("Условия использования")) { LegalView(file: "terms") }
            NavigationLink(L("Политика конфиденциальности")) { LegalView(file: "privacy") }
            Button(L("Отозвать согласие"), role: .destructive) { UserDefaults.standard.set(false, forKey: "consent") }
        }
    }
}
struct LookPage: View {
    @AppStorage("black") private var black = false
    @AppStorage("uiFont") private var ui = 0
    @AppStorage("answerFont") private var answer = 0
    @AppStorage("textSize") private var size = 1
    @AppStorage("haptics") private var haptics = true
    var body: some View {
        Form {
            Toggle(L("Чёрная тема"), isOn: $black)
            fonts(L("Шрифт интерфейса"), $ui); fonts(L("Шрифт ответов"), $answer)
            Picker(L("Размер текста"), selection: $size) { Text("S").tag(0); Text("M").tag(1); Text("L").tag(2) }
            Toggle(L("Вибрация"), isOn: $haptics)
        }
    }
    func fonts(_ title: String, _ value: Binding<Int>) -> some View {
        Picker(L(title), selection: value) { ForEach(Array(["System", "Serif", "Rounded", "Mono"].enumerated()), id: \.offset) { Text(L($0.element)).tag($0.offset) } }
    }
}
struct MemoryPage: View {
    @EnvironmentObject var engine: AetherEngine
    @AppStorage("memory") private var memory = ""
    @State private var new = ""
    @State private var phrase = ""
    @State private var response = ""
    @State private var learned = LocalNLU.learnedPhrases()
    var items: [String] { memory.split(separator: "\n").map(String.init) }
    var body: some View {
        List {
            Section(L("Заметки")) {
                TextField(L("Новая запись"), text: $new).onSubmit(addMemory)
                ForEach(Array(items.enumerated()), id: \.offset) { Text($0.element) }
                    .onDelete { set in var a = items; a.remove(atOffsets: set); memory = a.joined(separator: "\n") }
                Button(L("Обновить сводку")) {
                let topics = engine.chats.prefix(10).map(\.title).joined(separator: "; ")
                    if !topics.isEmpty {
                        memory = (items.filter { !$0.hasPrefix("Сводка:") } + [L("Сводка: ") + topics]).joined(separator: "\n")
                    }
                }
                Button(L("Очистить память"), role: .destructive) { memory = "" }
            }
            Section(L("Обученные фразы")) {
                TextField(L("Фраза пользователя"), text: $phrase)
                TextField(L("Ответ Бубена"), text: $response, axis: .vertical)
                Button(L("Добавить фразу"), action: addLearnedPhrase)
                    .disabled(phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                ForEach(learned) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.phrase).font(.headline)
                        Text(item.response).foregroundStyle(.secondary)
                    }
                }
                .onDelete { offsets in
                    learned.remove(atOffsets: offsets)
                    LocalNLU.saveLearnedPhrases(learned)
                }
            }
        }
    }

    private func addMemory() {
        let entry = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entry.isEmpty else { return }
        memory = (items + [entry]).joined(separator: "\n")
        new = ""
    }

    private func addLearnedPhrase() {
        let question = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        let answer = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !answer.isEmpty else { return }
        learned.append(LearnedPhrase(phrase: question, response: answer))
        LocalNLU.saveLearnedPhrases(learned)
        phrase = ""
        response = ""
    }
}
struct NotifyPage: View {
    @AppStorage("notify") private var notify = false
    var body: some View {
        Form { Toggle(L("Уведомления"), isOn: $notify) }
            .onChange(of: notify) { _, on in
                if on { Task { notify = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false } }
            }
    }
}
struct DataPage: View {
    @EnvironmentObject var engine: AetherEngine
    @AppStorage("lang") private var lang = "ru"
    @State private var resetError: String?
    var json: Data { (try? JSONEncoder().encode(engine.chats)) ?? Data() }
    var body: some View {
        Form {
            Text("\(L("Чаты")): \(engine.chats.count), \(json.count / 1024) \(lang == "en" ? "KB" : "КБ")")
            ShareLink(L("Экспорт в JSON"), item: String(decoding: json, as: UTF8.self))
            Button(L("Очистить кэш")) { URLCache.shared.removeAllCachedResponses() }
            Button(L("Сбросить все данные"), role: .destructive) {
                do {
                    for key in ["apiKey", "serverToken", "telegramInitData"] {
                        try CredentialStore.set("", for: key)
                    }
                    engine.chats = []
                    engine.newChat()
                    if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
                } catch {
                    resetError = error.localizedDescription
                }
            }
        }
        .alert(L("Не удалось сбросить данные"), isPresented: Binding(
            get: { resetError != nil },
            set: { if !$0 { resetError = nil } }
        )) {
            Button(L("Понятно"), role: .cancel) { resetError = nil }
        } message: {
            Text(resetError ?? "")
        }
    }
}
struct HelpPage: View {
    @State private var text = ""
    var body: some View {
        Form {
            TextField(L("Опишите проблему"), text: $text, axis: .vertical)
            ShareLink(L("Отправить"), item: text).disabled(text.isEmpty)
        }
    }
}

private enum ServiceStatus: String, CaseIterable, Identifiable {
        case maintenance
        case region
        case blocked

        var id: String { rawValue }

        var title: String {
            switch self {
            case .maintenance: L("Техническое обслуживание")
            case .region: L("Сервис недоступен в регионе")
            case .blocked: L("Аккаунт заблокирован")
            }
        }

        var symbol: String {
            switch self {
            case .maintenance: "wrench.and.screwdriver"
            case .region: "globe.europe.africa"
            case .blocked: "hand.raised"
            }
        }

        var message: String {
            switch self {
            case .maintenance: L("Мы проводим технические работы. Попробуйте вернуться немного позже.")
            case .region: L("Сейчас Buben недоступен в вашем регионе. Мы сообщим, когда доступ появится.")
            case .blocked: L("Отправка сообщений временно отключена для этого аккаунта. Если вы считаете, что это ошибка, обратитесь в поддержку.")
            }
        }
    }

private struct StatusTestPage: View {
        @State private var selectedStatus: ServiceStatus?

        var body: some View {
            Form {
                Section(L("Предпросмотр экранов")) {
                    ForEach(ServiceStatus.allCases) { status in
                        Button(status.title) { selectedStatus = status }
                    }
                }
                Text(L("Эти экраны доступны здесь только для проверки интерфейса."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle(L("Тестовые экраны"))
            .sheet(item: $selectedStatus) { status in
                ServiceStatusView(status: status)
            }
        }
    }

private struct ServiceStatusView: View {
        let status: ServiceStatus
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            ZStack {
                LiveBackground()
                VStack(spacing: 22) {
                    Image(systemName: status.symbol)
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(.white.opacity(0.88))
                        .frame(width: 84, height: 84)
                        .glass(RoundedRectangle(cornerRadius: 26))
                    Text(status.title)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                    Text(status.message)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                    Button(L("Понятно")) { dismiss() }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .glass(Capsule())
                }
                .padding(28)
                .frame(maxWidth: 420)
                .glass(RoundedRectangle(cornerRadius: 32))
                .padding(24)
            }
            .preferredColorScheme(.dark)
            .presentationDragIndicator(.visible)
        }
}
