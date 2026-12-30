import SwiftUI
import Security
func resource(_ name: String, _ ext: String) -> Data { Bundle.main.url(forResource: name, withExtension: ext).flatMap { try? Data(contentsOf: $0) } ?? Data() }
private let dictionary: [String: String] = {
    let decoder = JSONDecoder()
    let base = (try? decoder.decode([String: String].self, from: resource("tr", "json"))) ?? [:]
    let additional = (try? decoder.decode([String: String].self, from: resource("tr_extra", "json"))) ?? [:]
    return base.merging(additional) { _, newer in newer }
}()
func L(_ s: String) -> String { UserDefaults.standard.string(forKey: "lang") == "en" ? dictionary[s] ?? s : s }

enum CredentialStore {
    static func value(for key: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "com.buben.app",
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            throw CredentialStoreError(status: status)
        }
        return value
    }

    static func set(_ value: String, for key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "com.buben.app",
            kSecAttrAccount as String: key
        ]
        if value.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw CredentialStoreError(status: status)
            }
            return
        }

        let data = Data(value.utf8)
        let attributes: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            let status = SecItemAdd(insert as CFDictionary, nil)
            guard status == errSecSuccess else { throw CredentialStoreError(status: status) }
        } else if updateStatus != errSecSuccess {
            throw CredentialStoreError(status: updateStatus)
        }
    }
}

private struct CredentialStoreError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? {
        (SecCopyErrorMessageString(status, nil) as String?) ?? "\(L("Ошибка хранилища ключей")) (\(status))"
    }
}
extension Theme { static func design(_ i: Int) -> Font.Design { [.default, .serif, .rounded, .monospaced][i] } }
struct Logo: View {
    var body: some View { if let i = UIImage(data: resource("logo", "png")) { Image(uiImage: i).resizable().scaledToFit().frame(width: 88, height: 88) } }
}
struct LiveBackground: View {
    @State private var move = false
    @AppStorage("black") private var black = false
    var body: some View {
        ZStack {
            (black ? Color.black : Theme.bg)
            Circle().fill(Theme.blue.opacity(0.35)).blur(radius: 80).offset(x: move ? -80 : -180, y: move ? 40 : 160)
            Circle().fill(.white.opacity(0.1)).blur(radius: 80).offset(x: move ? 100 : 180, y: move ? -60 : -160)
        }.ignoresSafeArea()
        .onAppear { withAnimation(.easeInOut(duration: 14).repeatForever()) { move = true } }
    }
}
