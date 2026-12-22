import Foundation
import Network
import Observation
import os

enum ServiceStatus: Sendable {
    case unknown, online, offline
}

enum SettingsKey {
    static let checkInterval = "checkInterval"
    static let checkTimeout = "checkTimeout"
    static let showMenuBarExtra = "showMenuBarExtra"
    static let appearance = "appearance"
    static let language = "language"
}

@MainActor
@Observable
final class StatusMonitor {
    private(set) var statuses: [UUID: ServiceStatus] = [:]
    private(set) var lastCheck: Date?
    private(set) var isChecking = false

    @ObservationIgnored private var loopTask: Task<Void, Never>?
    @ObservationIgnored private var servicesProvider: () -> [Service] = { [] }

    func status(for service: Service) -> ServiceStatus {
        statuses[service.id] ?? .unknown
    }

    func start(services: @escaping () -> [Service]) {
        servicesProvider = services
        restart()
    }

    func restart() {
        loopTask?.cancel()
        loopTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.checkAll()
                try? await Task.sleep(for: .seconds(Self.interval))
            }
        }
    }

    func checkAll() async {
        let services = servicesProvider()
        let timeout = Self.timeout
        isChecking = true

        await withTaskGroup(of: (UUID, Bool).self) { group in
            for service in services {
                group.addTask { (service.id, await Reachability.check(service, timeout: timeout)) }
            }
            for await (id, isUp) in group {
                statuses[id] = isUp ? .online : .offline
            }
        }

        let ids = Set(servicesProvider().map(\.id))
        statuses = statuses.filter { ids.contains($0.key) }
        lastCheck = .now
        isChecking = false
    }

    private static var interval: Double {
        let value = UserDefaults.standard.double(forKey: SettingsKey.checkInterval)
        return value > 0 ? value : 30
    }

    private static var timeout: Double {
        let value = UserDefaults.standard.double(forKey: SettingsKey.checkTimeout)
        return value > 0 ? value : 4
    }
}

enum Reachability {
    static func check(_ service: Service, timeout: TimeInterval) async -> Bool {
        switch service.checkMethod {
        case .http:
            guard let url = service.url.flatMap(ServiceAddress.probeURL) else { return false }
            return await http(url, timeout: timeout)
        case .tcp:
            guard let host = service.host, let port = service.port else { return false }
            return await tcp(host: host, port: port, timeout: timeout)
        }
    }

    static func http(_ url: URL, timeout: TimeInterval) async -> Bool {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData,
                                 timeoutInterval: timeout)
        request.httpMethod = "GET"
        do {
            let (_, response) = try await session.data(for: request)
            return response is HTTPURLResponse
        } catch {
            return false
        }
    }

    static func tcp(host: String, port: Int, timeout: TimeInterval) async -> Bool {
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(clamping: port)) else { return false }

        return await withCheckedContinuation { continuation in
            let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
            let finished = OSAllocatedUnfairLock(initialState: false)

            let finish: @Sendable (Bool) -> Void = { result in
                let alreadyFinished = finished.withLock { done -> Bool in
                    defer { done = true }
                    return done
                }
                guard !alreadyFinished else { return }
                connection.cancel()
                continuation.resume(returning: result)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready: finish(true)
                case .failed, .waiting: finish(false)
                default: break
                }
            }
            connection.start(queue: .global(qos: .utility))
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { finish(false) }
        }
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return URLSession(configuration: config, delegate: StatusCheckTrustDelegate(), delegateQueue: nil)
    }()
}

private final class StatusCheckTrustDelegate: NSObject, URLSessionDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            return (.useCredential, URLCredential(trust: trust))
        }
        return (.performDefaultHandling, nil)
    }
}
