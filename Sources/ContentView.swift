import SwiftUI
struct ContentView: View {
    @EnvironmentObject var engine: AetherEngine
    @State private var history = false
    @State private var settings = false
    @State private var query = ""
    @State private var renaming: UUID?
    @State private var newName = ""
    @AppStorage("lang") private var lang = "ru"
    var found: [Chat] {
        engine.chats.filter { c in query.isEmpty || c.messages.contains { $0.text.localizedCaseInsensitiveContains(query) } }
            .sorted { $0.pinned && !$1.pinned }
    }
    var body: some View {
        NavigationStack {
            ChatView()
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button(L("Меню"), systemImage: "line.3.horizontal") { history = true } }
                    ToolbarItem(placement: .principal) { Text("Buben").font(.title3.weight(.heavy)) }
                    ToolbarItem(placement: .topBarTrailing) { Button(L("Новый чат"), systemImage: "plus.bubble") { engine.newChat() } }
                }
        }
        .sheet(isPresented: $history) {
            NavigationStack {
                List(found) { c in
                    Button((c.pinned ? "📌 " : "") + c.title) { engine.stop(); engine.current = c; history = false }
                        .swipeActions {
                            Button(L("Удалить"), role: .destructive) {
                                engine.chats.removeAll { $0.id == c.id }
                                if engine.current.id == c.id { engine.newChat() }
                            }
                            Button(L("Переименовать")) { newName = c.title; renaming = c.id }
                            Button(L("Закрепить")) { if let i = engine.chats.firstIndex(where: { $0.id == c.id }) { engine.chats[i].pinned.toggle() } }
                        }
                }
                .alert(L("Переименовать"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                    TextField("", text: $newName)
                    Button(L("Готово")) {
                        if let i = engine.chats.firstIndex(where: { $0.id == renaming }), !newName.isEmpty {
                            engine.chats[i].name = newName
                            if engine.current.id == renaming { engine.current.name = newName }
                        }
                    }
                }
                .searchable(text: $query, prompt: L("Поиск в содержимом чатов"))
                .navigationTitle(L("Buben"))
                .toolbar { Button(L("Настройки"), systemImage: "gearshape") { settings = true } }
                .sheet(isPresented: $settings) { SettingsView() }
            }
        }
    }
}
