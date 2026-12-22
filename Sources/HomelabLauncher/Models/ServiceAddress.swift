import Foundation

enum ServiceAddress {
    private static let blockedSchemes: Set<String> = ["file", "javascript", "data", "blob", "about"]

    static func isWeb(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased())
    }

    static func isBlocked(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return true }
        return blockedSchemes.contains(scheme)
    }

    static func removingCredentials(_ address: String) -> String {
        let authorityStart = address.range(of: "://")?.upperBound ?? address.startIndex
        let rest = address[authorityStart...]
        let authorityEnd = rest.firstIndex { "/?#\\".contains($0) } ?? rest.endIndex
        guard let at = rest[..<authorityEnd].lastIndex(of: "@") else { return address }

        let scheme = address[..<authorityStart].lowercased()
        let isWeb = ["", "http://", "https://"].contains(scheme.trimmingCharacters(in: .whitespaces))
        let user = rest[..<at].prefix { $0 != ":" }
        let kept = isWeb || user.isEmpty ? "" : "\(user)@"
        return address[..<authorityStart] + kept + rest[rest.index(after: at)...]
    }

    static func probeURL(for url: URL) -> URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.user = nil
        parts.password = nil
        parts.path = "/"
        parts.query = nil
        parts.fragment = nil
        return parts.url
    }
}
