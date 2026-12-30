import SwiftUI
struct LegalView: View {
    let file: String
    @AppStorage("lang") private var lang = "ru"

    private var pageTitle: String {
        switch file {
        case "terms": L("Условия использования")
        case "privacy": L("Политика конфиденциальности")
        default: L("Согласие")
        }
    }

    var body: some View {
        ScrollView {
            Text(String(decoding: resource(lang == "en" ? file + "_en" : file, "txt"), as: UTF8.self)).padding()
            if file != "consent",
               let rawURL = String(data: resource(file + "_url", "txt"), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
               let url = URL(string: rawURL),
               url.scheme == "https" {
                Link(L("Telegram ›"), destination: url)
            }
        }
        .navigationTitle(pageTitle)
    }
}
struct GateView: View {
    @AppStorage("entered") private var entered = false
    @AppStorage("consent") private var consent = false
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Logo()
                if entered { LegalView(file: "consent") } else { Spacer() }
                NavigationLink(L("Условия использования")) { LegalView(file: "terms") }
                NavigationLink(L("Политика конфиденциальности")) { LegalView(file: "privacy") }
                Button(L(entered ? "Продолжить" : "Продолжить через Telegram")) { if entered { consent = true } else { entered = true } }
                    .padding().glass(Capsule())
            }.padding().background(LiveBackground())
        }
    }
}
