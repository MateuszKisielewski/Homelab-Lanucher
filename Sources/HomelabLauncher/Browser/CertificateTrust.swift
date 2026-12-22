import AppKit
import CryptoKit
@preconcurrency import Security

@MainActor
enum CertificateTrust {
    private static let storageKey = "trustedCertificates"
    private static var pending: [String: Task<Bool, Never>] = [:]

    private static var stored: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: storageKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    static func key(host: String, port: Int) -> String {
        "\(host.lowercased()):\(port)"
    }

    static func hasException(for url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host() else { return false }
        return stored[key(host: host, port: url.port ?? 443)] != nil
    }

    static func forgetAll() {
        stored = [:]
    }

    static func fingerprint(of trust: SecTrust) -> String? {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = chain.first else { return nil }
        let digest = SHA256.hash(data: SecCertificateCopyData(leaf) as Data)
        return digest.map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    static func isTrustedBySystem(_ trust: SecTrust) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: SecTrustEvaluateWithError(trust, nil))
            }
        }
    }

    static func isAccepted(
        key: String, fingerprint: String,
        ask: @escaping @MainActor (NSAlert) async -> NSApplication.ModalResponse?
    ) async -> Bool {
        let known = stored[key]
        if known == fingerprint { return true }

        let request = "\(key) \(fingerprint)"
        if let running = pending[request] { return await running.value }

        let task = Task { @MainActor in
            await ask(makeAlert(key: key, fingerprint: fingerprint, changed: known != nil)) == .alertSecondButtonReturn
        }
        pending[request] = task
        let accepted = await task.value
        pending[request] = nil
        if accepted { stored[key] = fingerprint }
        return accepted
    }

    private static func makeAlert(key: String, fingerprint: String, changed: Bool) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = changed ? .critical : .warning
        alert.messageText = changed
            ? tr("The certificate of \(key) has changed", "Certyfikat \(key) się zmienił")
            : tr("Trust the certificate of \(key)?", "Zaufać certyfikatowi \(key)?")
        let explanation = changed
            ? tr(
                "This is normal after the service was reinstalled or renewed its certificate. If you did not expect it, someone may be intercepting the connection.",
                "To normalne po ponownej instalacji usługi albo odnowieniu certyfikatu. Jeśli się tego nie spodziewasz, ktoś może przechwytywać połączenie."
            )
            : tr(
                "macOS can’t verify this certificate. That is common for self-signed certificates in a homelab. Trust it only if this is your own service.",
                "macOS nie może zweryfikować tego certyfikatu. W homelabie to częste, bo usługi same podpisują swoje certyfikaty. Zaufaj mu tylko wtedy, gdy to Twoja usługa."
            )
        alert.informativeText = "\(explanation)\n\nSHA-256:\n\(fingerprint)"
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        alert.addButton(withTitle: tr("Trust", "Zaufaj"))
        return alert
    }
}
