import SwiftUI
@main struct BubenApp: App {
    @StateObject private var engine = AetherEngine()
    @AppStorage("entered") private var entered = false
    @AppStorage("consent") private var consent = false
    @AppStorage("textSize") private var size = 1
    @AppStorage("uiFont") private var font = 0
    var body: some Scene {
        WindowGroup {
            Group { if entered && consent { ContentView() } else { GateView() } }
                .environmentObject(engine).preferredColorScheme(.dark)
                .fontDesign(Theme.design(font))
                .dynamicTypeSize([DynamicTypeSize.small, .large, .xxLarge][size])
        }
    }
}
