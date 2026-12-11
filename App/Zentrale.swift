// Verbindung zur Zentrale. Die App spricht nie direkt mit dem Modell, nur mit https://<zentrale>/api/lokale-ki/...
// Anmeldung wie jedes Gerät: einmal Passwort an /api/login, das Cookie "dorf" ist der eigene Schlüssel dieses iPhones.
// Er liegt in einer Datei der App (nicht im Schlüsselbund, weil die App in LiveContainer läuft).
// Vertrauen: Das Zertifikat der Zentrale ist mit dem eigenen Stamm "AI-Village Dorf" signiert (Zertifikat.swift), nur diesem wird vertraut.
import Foundation
import Security

enum ZentraleFehler: LocalizedError {
    case nichtAngemeldet, passwort, meldung(String), netz(String)
    var errorDescription: String? {
        switch self {
        case .nichtAngemeldet: return "Nicht angemeldet"
        case .passwort: return "Passwort stimmt nicht"
        case .meldung(let t): return t
        case .netz(let t): return t
        }
    }
}

final class Zentrale: NSObject, URLSessionDelegate {
    static let standardAdresse = "https://192.168.178.22:8443"
    private(set) var adresse: String
    private var token: String?
    private lazy var sitzung: URLSession = {
        let k = URLSessionConfiguration.default
        k.httpShouldSetCookies = false
        k.httpCookieAcceptPolicy = .never
        k.timeoutIntervalForRequest = 20
        k.waitsForConnectivity = false
        return URLSession(configuration: k, delegate: self, delegateQueue: nil)
    }()

    private static var datei: URL {
        let o = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: o, withIntermediateDirectories: true)
        return o.appendingPathComponent("zugang.json")
    }

    override init() {
        let z = (try? Data(contentsOf: Zentrale.datei)).flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        adresse = z["adresse"] ?? Zentrale.standardAdresse
        token = z["token"]
        super.init()
    }

    var angemeldet: Bool { token != nil }

    private func speichere() {
        var z = ["adresse": adresse]
        if let token { z["token"] = token }
        try? JSONEncoder().encode(z).write(to: Zentrale.datei, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func abmelden() { token = nil; speichere() }

    // MARK: Vertrauen nur dem eigenen Stamm
    private static let stamm: SecCertificate? = {
        let b64 = Zertifikat.stammPEM.components(separatedBy: "\n").filter { !$0.hasPrefix("-----") }.joined()
        guard let d = Data(base64Encoded: b64) else { return nil }
        return SecCertificateCreateWithData(nil, d as CFData)
    }()

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = challenge.protectionSpace.serverTrust, let stamm = Zentrale.stamm else {
            return completionHandler(.performDefaultHandling, nil)
        }
        SecTrustSetAnchorCertificates(trust, [stamm] as CFArray)
        SecTrustSetAnchorCertificatesOnly(trust, true)
        var fehler: CFError?
        if SecTrustEvaluateWithError(trust, &fehler) { completionHandler(.useCredential, URLCredential(trust: trust)) }
        else { completionHandler(.cancelAuthenticationChallenge, nil) }
    }

    // MARK: Anfragen
    private func anfrage(_ weg: String, methode: String = "GET", body: Any? = nil, mitToken: Bool = true) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: adresse + weg) else { throw ZentraleFehler.netz("Adresse stimmt nicht") }
        var r = URLRequest(url: url)
        r.httpMethod = methode
        r.setValue("LokaleKI-iPhone", forHTTPHeaderField: "User-Agent")
        if let body {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        if mitToken {
            guard let token else { throw ZentraleFehler.nichtAngemeldet }
            r.setValue("dorf=" + token, forHTTPHeaderField: "Cookie")
        }
        do {
            let (d, a) = try await sitzung.data(for: r)
            guard let h = a as? HTTPURLResponse else { throw ZentraleFehler.netz("Keine Antwort") }
            if h.statusCode == 401 && mitToken { token = nil; speichere(); throw ZentraleFehler.nichtAngemeldet }
            if h.statusCode >= 300 {
                let f = try? JSONDecoder().decode(Fehler.self, from: d)
                throw ZentraleFehler.meldung(f?.fehler ?? "Fehler \(h.statusCode)")
            }
            return (d, h)
        } catch let e as ZentraleFehler { throw e }
        catch { throw ZentraleFehler.netz("Zentrale nicht erreichbar. Im WLAN oder mit Tailscale?") }
    }

    private func hole<T: Decodable>(_ weg: String, methode: String = "GET", body: Any? = nil) async throws -> T {
        let (d, _) = try await anfrage(weg, methode: methode, body: body)
        return try JSONDecoder().decode(T.self, from: d)
    }

    func anmelden(adresse a: String, passwort: String) async throws {
        adresse = a.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        do {
            let (_, h) = try await anfrage("/api/login", methode: "POST", body: ["passwort": passwort], mitToken: false)
            guard let t = Format.token(ausSetCookie: h.value(forHTTPHeaderField: "Set-Cookie")) else { throw ZentraleFehler.meldung("Kein Schlüssel bekommen") }
            token = t; speichere()
        } catch ZentraleFehler.meldung(let m) where m.contains("Passwort") { throw ZentraleFehler.passwort }
    }

    func stand() async throws -> Stand { try await hole("/api/lokale-ki") }
    func chats() async throws -> [ChatKopf] { (try await hole("/api/lokale-ki/chats") as ChatListe).chats }
    func chat(_ id: String) async throws -> Chat { try await hole("/api/lokale-ki/chat?id=" + id) }
    func sende(_ text: String, id: String?) async throws -> String {
        var b: [String: Any] = ["text": text]
        if let id { b["id"] = id }
        return (try await hole("/api/lokale-ki/chat", methode: "POST", body: b) as Gesendet).id
    }
    func stopp(_ id: String) async throws { _ = try await anfrage("/api/lokale-ki/stopp", methode: "POST", body: ["id": id]) }
    /// Schalter, Modell, "Geht aus nach". Antwort ist der neue Stand, bei laufender Antwort mit "frage" (dann mit sicher: true nochmal)
    func schalte(_ b: [String: Any]) async throws -> Stand { try await hole("/api/lokale-ki", methode: "POST", body: b) }
    func einschalten() async throws { _ = try await schalte(["an": true]) }
    func zuruecknehmen(_ id: String, nr: Int) async throws { _ = try await hole("/api/lokale-ki/zurueck", methode: "POST", body: ["id": id, "nr": nr]) as Zurueck }
}
