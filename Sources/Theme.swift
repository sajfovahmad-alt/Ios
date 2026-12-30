import SwiftUI
enum Theme { static var bg: Color { UserDefaults.standard.bool(forKey: "black") ? .black : Color(red: 0.071, green: 0.071, blue: 0.078) }; static let blue = Color(red: 0.29, green: 0.49, blue: 1) }
extension View {
    @ViewBuilder func glass<S: Shape>(_ shape: S) -> some View {
        if #available(iOS 26.0, *) { glassEffect(.regular.interactive(), in: shape) }
        else { background(.ultraThinMaterial, in: shape) }
    }
}
struct GlassBox<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer { content } } else { content }
    }
}
