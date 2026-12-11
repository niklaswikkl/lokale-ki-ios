// Chats ohne Verbindung lesen (Etappe 9): Liste und jeder geöffnete Chat liegen als Kopie in den App-Dateien.
// Nur lesen, Schreiben geht erst wieder mit Verbindung. Nichts davon verlässt das iPhone.
import Foundation

enum Ablage {
    private static var ordner: URL {
        let o = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("ablage", isDirectory: true)
        try? FileManager.default.createDirectory(at: o, withIntermediateDirectories: true)
        return o
    }
    private static func datei(_ name: String) -> URL {
        ordner.appendingPathComponent(String(name.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }.prefix(60)) + ".json")
    }
    private static func schreib<T: Encodable>(_ x: T, _ name: String) {
        try? JSONEncoder().encode(x).write(to: datei(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    private static func lies<T: Decodable>(_ name: String) -> T? {
        (try? Data(contentsOf: datei(name))).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    struct Stempel: Codable { var zeit: Date; var offen: String? }

    static func merke(chats: [ChatKopf]) { schreib(chats, "chats"); stempel(offen: nil) }
    static func merke(chat: Chat) { schreib(chat, "chat-" + chat.id); stempel(offen: chat.id) }
    private static func stempel(offen: String?) {
        var s: Stempel = lies("stempel") ?? Stempel(zeit: Date())
        s.zeit = Date(); if let offen { s.offen = offen }
        schreib(s, "stempel")
    }
    static func chats() -> [ChatKopf] { lies("chats") ?? [] }
    static func chat(_ id: String) -> Chat? { lies("chat-" + id) }
    static var stand: Stempel? { lies("stempel") }
    static func hat(_ id: String) -> Bool { FileManager.default.fileExists(atPath: datei("chat-" + id).path) }
    static func leeren() { try? FileManager.default.removeItem(at: ordner) }
}
