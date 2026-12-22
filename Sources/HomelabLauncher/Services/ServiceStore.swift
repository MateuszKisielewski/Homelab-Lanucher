import Foundation
import Observation

struct ServicesExport: Codable {
    var version: Int = 1
    var exportedAt: Date = .now
    var services: [Service]
}

@MainActor
@Observable
final class ServiceStore {
    private(set) var services: [Service] = [] {
        didSet {
            save()
            onChange?()
        }
    }

    @ObservationIgnored var onChange: (() -> Void)?

    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL
        services = load() ?? Service.samples
    }

    var categories: [String] {
        let unique = Set(services.map(\.category).filter { !$0.isEmpty })
        return unique.sorted { $0.compare($1, locale: Locale(identifier: "pl_PL")) == .orderedAscending }
    }

    func add(_ service: Service) {
        services.append(service)
    }

    func update(_ service: Service) {
        guard let index = services.firstIndex(where: { $0.id == service.id }) else { return }
        services[index] = service
    }

    func delete(_ service: Service) {
        services.removeAll { $0.id == service.id }
    }

    func swap(_ first: UUID, _ second: UUID) {
        guard first != second,
              let a = services.firstIndex(where: { $0.id == first }),
              let b = services.firstIndex(where: { $0.id == second }) else { return }
        services.swapAt(a, b)
    }

    func move(from source: IndexSet, to destination: Int) {
        services.move(fromOffsets: source, toOffset: destination)
    }

    func resetToSamples() {
        services = Service.samples
    }

    func exportData() throws -> Data {
        try Self.encoder.encode(ServicesExport(services: services))
    }

    static func decodeImport(_ data: Data) throws -> [Service] {
        if let wrapped = try? decoder.decode(ServicesExport.self, from: data) {
            return wrapped.services
        }
        return try decoder.decode([Service].self, from: data)
    }

    func importServices(_ imported: [Service], replace: Bool) {
        if replace {
            services = imported
            return
        }
        var merged = services
        for service in imported {
            if let index = merged.firstIndex(where: { $0.id == service.id }) {
                merged[index] = service
            } else {
                merged.append(service)
            }
        }
        services = merged
    }

    private func load() -> [Service]? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        guard let loaded = try? Self.decodeImport(data) else { return nil }
        if String(decoding: data, as: UTF8.self).contains("@"),
           let cleaned = try? Self.encoder.encode(ServicesExport(services: loaded)) {
            try? cleaned.write(to: fileURL, options: .atomic)
        }
        return loaded
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try exportData().write(to: fileURL, options: .atomic)
        } catch {
            NSLog("HomelabLauncher: nie udało się zapisać usług: \(error)")
        }
    }

    static var defaultFileURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "HomelabLauncher", directoryHint: .isDirectory)
            .appending(path: "services.json")
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
