import SwiftUI
struct SettingsView: View {
    @EnvironmentObject var engine: AetherEngine
    @Environment(\.dismiss) private var dismiss
    @AppStorage("server") private var server = ""
    @AppStorage("style") private var style = "Дружелюбный"
    @AppStorage("traits") private var traits = ""
    @AppStorage("custom") private var custom = ""
    @AppStorage("lang") private var lang = "ru"
    @AppStorage("effort") private var effort = "high"
    @AppStorage("autoVoice") private var autoVoice = false
    @AppStorage("engineMode") private var engineMode = "local"
    @AppStorage("apiBaseURL") private var apiBaseURL = ""
    @State private var apiKey = ""
    @AppStorage("apiModel") private var apiModel = ""
    @State private var serverToken = ""
    @State private var telegramInitData = ""
    @State private var credentialError: String?
    var body: some View {
        NavigationStack {
            Form {
                MoreSettings()
                Section(L("Личность")) {
                    Picker(L("Стиль общения Buben"), selection: $style) { ForEach(["Дружелюбный", "Слушатель", "Робот", "Ботан", "Циник"], id: \.self) { Text(L($0)) } }
                    TextField(L("Любознательный, умный, спокойный…"), text: $traits, axis: .vertical)
                    TextField(L("Как Buben должен отвечать?"), text: $custom, axis: .vertical)
                }
                Section(L("Голос")) {
                    Toggle(L("Озвучивать ответы"), isOn: $autoVoice)
                    Button(L("Проверить озвучку")) { engine.speak(L("Здравствуйте, это Бубен")) }
                }
                Section(L("Режим работы")) {
                    Picker(L("Режим работы"), selection: $engineMode) {
                        Text(L("Локальный движок (офлайн)")).tag("local")
                        Text(L("Прямой API")).tag("direct")
                        Text(L("Сервер Buben")).tag("server")
                    }
                    .pickerStyle(.menu)
                    if engineMode == "direct" {
                        TextField(L("Base URL"), text: $apiBaseURL)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .keyboardType(.URL)
                        SecureField(L("API Key"), text: $apiKey)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField(L("Модель API"), text: $apiModel)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        Text(L("Поддерживаются OpenAI- и Groq-совместимые API."))
                            .font(.footnote).foregroundStyle(.secondary)
                    } else if engineMode == "server" {
                        TextField(L("Base URL сервера"), text: $server)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .keyboardType(.URL)
                        SecureField(L("Токен сервера"), text: $serverToken)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        SecureField(L("Telegram initData"), text: $telegramInitData)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        Picker(L("Усилие"), selection: $effort) {
                            Text(L("Низкий")).tag("low"); Text(L("Средний")).tag("medium"); Text(L("Высокий")).tag("high")
                            Text(L("Сверхвысокий")).tag("very_high"); Text(L("Максимальный")).tag("maximum")
                        }
                    }
                }
                Button(L("Очистить историю"), role: .destructive) { engine.chats = []; engine.newChat() }
            }
            .navigationTitle(L("Настройки"))
            .toolbar { Button(L("Готово")) { dismiss() } }
            .onAppear(perform: loadCredentials)
            .onChange(of: apiKey) { _, value in saveCredential(value, key: "apiKey") }
            .onChange(of: serverToken) { _, value in saveCredential(value, key: "serverToken") }
            .onChange(of: telegramInitData) { _, value in saveCredential(value, key: "telegramInitData") }
            .alert(L("Не удалось сохранить секрет"), isPresented: Binding(
                get: { credentialError != nil },
                set: { if !$0 { credentialError = nil } }
            )) {
                Button(L("Понятно"), role: .cancel) { credentialError = nil }
            } message: {
                Text(credentialError ?? "")
            }
        }
    }

    private func loadCredentials() {
        do {
            apiKey = try CredentialStore.value(for: "apiKey") ?? ""
            serverToken = try CredentialStore.value(for: "serverToken") ?? ""
            telegramInitData = try CredentialStore.value(for: "telegramInitData") ?? ""
        } catch {
            credentialError = error.localizedDescription
        }
    }

    private func saveCredential(_ value: String, key: String) {
        do {
            try CredentialStore.set(value, for: key)
        } catch {
            credentialError = error.localizedDescription
        }
    }
}
