import Foundation

enum CheckMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case http
    case tcp

    var id: String { rawValue }

    var label: String {
        switch self {
        case .http: "HTTP"
        case .tcp: "TCP"
        }
    }
}

struct Service: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var address: String
    var symbol: String
    var color: ServiceColor
    var category: String
    var checkMethod: CheckMethod = .http

    init(
        id: UUID = UUID(),
        name: String,
        address: String,
        symbol: String,
        color: ServiceColor,
        category: String,
        checkMethod: CheckMethod = .http
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.symbol = symbol
        self.color = color
        self.category = category
        self.checkMethod = checkMethod
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        address = ServiceAddress.removingCredentials(try c.decode(String.self, forKey: .address))
        symbol = (try? c.decode(String.self, forKey: .symbol)) ?? "server.rack"
        color = (try? c.decode(ServiceColor.self, forKey: .color)) ?? .blue
        category = (try? c.decode(String.self, forKey: .category)) ?? "Inne"
        checkMethod = (try? c.decode(CheckMethod.self, forKey: .checkMethod)) ?? .http
    }

    static func blank(category: String = "") -> Service {
        Service(name: "", address: "", symbol: "server.rack", color: .blue, category: category)
    }
}

extension Service {
    var url: URL? {
        let trimmed = ServiceAddress.removingCredentials(
            address.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !trimmed.isEmpty else { return nil }
        let withScheme = trimmed.contains("://") ? trimmed : "http://\(trimmed)"
        guard let url = URL(string: withScheme), url.host() != nil,
              !ServiceAddress.isBlocked(url) else { return nil }
        return url
    }

    var host: String? { url?.host() }

    var port: Int? {
        guard let url else { return nil }
        if let port = url.port { return port }
        return url.scheme?.lowercased() == "https" ? 443 : 80
    }

    var displayHost: String { host ?? address }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && url != nil
    }
}

extension Service {
    static var samples: [Service] {
        [
            Service(name: "Example", address: "192.168.1.1:1234", symbol: "server.rack",
                    color: .blue, category: tr("Other", "Inne")),
        ]
    }
}
