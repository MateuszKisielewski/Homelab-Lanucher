import Foundation

@MainActor
enum LoginStore {
    private static var logins: [URLProtectionSpace: URLCredential] = [:]

    static func login(for space: URLProtectionSpace) -> URLCredential? {
        logins[space]
    }

    static func remember(_ login: URLCredential, for space: URLProtectionSpace) {
        logins[space] = login
    }

    static func forget(_ space: URLProtectionSpace) {
        logins[space] = nil
    }

    static func forgetAll() {
        logins = [:]
    }
}
