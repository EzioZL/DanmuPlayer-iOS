import Foundation

@MainActor
final class SessionStore: ObservableObject {
    static let cookieKey = "bilibili-cookie"
    @Published private(set) var isLoggedIn: Bool

    init() {
        isLoggedIn = !(KeychainStore.load(Self.cookieKey) ?? "").isEmpty
    }

    func saveCookie(_ cookie: String) {
        KeychainStore.save(cookie, for: Self.cookieKey)
        isLoggedIn = true
    }

    func logout() {
        KeychainStore.delete(Self.cookieKey)
        isLoggedIn = false
    }
}
