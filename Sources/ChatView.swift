import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
struct ChatView: View {
    @EnvironmentObject var engine: AetherEngine
    @StateObject private var voiceInput = SpeechInput()
    @State private var text = ""
    @AppStorage("lang") private var lang = "ru"
    @AppStorage("answerFont") private var answerFont = 0
    @AppStorage("haptics") private var haptics = true
    @State private var photo: PhotosPickerItem?
    @State private var image: String?
    @State private var file: (name: String, text: String)?
    @State private var importing = false
    @State private var alertTitle = ""
    @State private var alertMessage: String?
    @State private var voiceStartTask: Task<Void, Never>?
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if engine.current.messages.isEmpty {
                    Logo().padding(.top, 120)
                    Text(L("Здравствуйте,")).font(.largeTitle.bold()).multilineTextAlignment(.center)
                }
                ForEach(engine.current.messages) { m in
                    VStack(alignment: .leading) {
                        Text(m.text).fontDesign(m.mine ? nil : Theme.design(answerFont)).textSelection(.enabled).padding(m.mine ? 12 : 0)
                            .background {
                                if m.mine {
                                    UnevenRoundedRectangle(
                                        topLeadingRadius: 22,
                                        bottomLeadingRadius: 22,
                                        bottomTrailingRadius: 6,
                                        topTrailingRadius: 22
                                    )
                                    .fill(Color.white.opacity(0.12))
                                }
                            }
                        if !m.mine {
                            HStack {
                                Button(L("Озвучить"), systemImage: "speaker.wave.2") { engine.speak(m.text) }
                                Button(L("Копировать"), systemImage: "doc.on.doc") { UIPasteboard.general.string = m.text }
                                Button("+", systemImage: m.rating == 1 ? "hand.thumbsup.fill" : "hand.thumbsup") { rate(m, 1) }
                                Button("-", systemImage: m.rating == -1 ? "hand.thumbsdown.fill" : "hand.thumbsdown") { rate(m, -1) }
                            }.labelStyle(.iconOnly).foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: m.mine ? .trailing : .leading)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if engine.busy { ProgressView(L("Разбираюсь в запросе")) }
            }.padding().animation(.spring, value: engine.current.messages.count)
        }
        .defaultScrollAnchor(engine.current.messages.isEmpty ? .top : .bottom)
        .background(LiveBackground())
        .sensoryFeedback(.impact, trigger: engine.current.messages.count) { _, _ in haptics }
        .safeAreaInset(edge: .bottom) { input }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .sourceCode, .json]) { result in
            switch result {
            case .success(let url):
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    let contents = try String(contentsOf: url, encoding: .utf8)
                    file = (url.lastPathComponent, String(contents.prefix(20000)))
                } catch {
                    showError(L("Не удалось открыть файл"), error.localizedDescription)
                }
            case .failure(let error):
                showError(L("Не удалось открыть файл"), error.localizedDescription)
            }
        }
        .alert(alertTitle, isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button(L("Понятно"), role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "")
        }
        .onChange(of: voiceInput.error) { _, message in
            guard let message else { return }
            showError(L("Ошибка распознавания речи"), message)
            voiceInput.error = nil
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self),
                          let jpeg = UIImage(data: data)?.jpegData(compressionQuality: 0.6) else {
                        showError(L("Не удалось загрузить фото."), L("Проверьте доступ к выбранному изображению."))
                        return
                    }
                    image = "data:image/jpeg;base64,\(jpeg.base64EncodedString())"
                } catch {
                    showError(L("Не удалось загрузить фото."), error.localizedDescription)
                }
            }
        }
        .onDisappear {
            voiceStartTask?.cancel()
            voiceInput.stop()
        }
    }
    var input: some View {
        GlassBox {
            VStack(alignment: .leading) {
                if image != nil { Button(L("Фото прикреплено ✕")) { image = nil; photo = nil } }
                if let file { Button("\(file.name) ✕") { self.file = nil } }
                TextField(L("Спросите Бубен"), text: $text, axis: .vertical).lineLimit(1...5)
                HStack(spacing: 16) {
                    PhotosPicker(selection: $photo, matching: .images) { Image(systemName: "photo") }
                    Button(L("Файл"), systemImage: "paperclip") { importing = true }.labelStyle(.iconOnly)
                    Button(action: toggleVoiceInput) {
                        Image(systemName: voiceInput.isRecording ? "stop.circle.fill" : "mic")
                    }
                    .foregroundStyle(voiceInput.isRecording ? Color.red : Color.primary)
                    .accessibilityLabel(L(voiceInput.isRecording ? "Остановить голосовой ввод" : "Голосовой ввод"))
                    Menu {
                        ForEach(BotModel.allCases) { m in
                            Button { engine.newChat(m) } label: { Text(m.title); Text(m.note) }.disabled(m.locked)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "circle.hexagongrid.fill")
                            Text(engine.current.model.title)
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                    }
                    .glass(Capsule())
                    Spacer()
                    Button(action: submit) { Image(systemName: engine.busy ? "stop.fill" : "arrow.up").padding(10) }
                        .glass(Circle())
                }
            }.padding(14).glass(RoundedRectangle(cornerRadius: 32))
        }.padding(.horizontal, 8).padding(.bottom, 12)
    }
    func rate(_ m: Message, _ v: Int) {
        guard let i = engine.current.messages.firstIndex(where: { $0.id == m.id }) else { return }
        engine.current.messages[i].rating = m.rating == v ? nil : v
        if let c = engine.chats.firstIndex(where: { $0.id == engine.current.id }) { engine.chats[c] = engine.current }
    }
    func submit() {
        if engine.busy { engine.stop(); return }
        if voiceInput.isRecording { voiceInput.stop() }
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty && image == nil && file == nil { return }
        var full = q
        if let file { full += "\n\n\(file.name):\n\(file.text)" }
        engine.send(full, image: image, file: file?.name)
        text = ""; image = nil; photo = nil; file = nil
    }

    private func toggleVoiceInput() {
        if voiceInput.isRecording {
            voiceInput.stop()
            return
        }
        voiceStartTask = Task {
            do {
                try await voiceInput.start(language: lang == "en" ? "en-US" : "ru-RU")
            } catch {
                if !Task.isCancelled {
                    showError(L("Голосовой ввод недоступен"), error.localizedDescription)
                }
            }
        }
    }

    private func showError(_ title: String, _ message: String) {
        alertTitle = title
        alertMessage = message
    }
}
