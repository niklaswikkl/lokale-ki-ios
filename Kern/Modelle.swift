// Daten der Zentrale (lokale-ki-chat.js, lokale-ki.js), so wie /api/lokale-ki/... sie liefert.
// Alles optional und tolerant: Neue Felder der Zentrale dürfen die App nie zum Absturz bringen.
import Foundation

struct ChatKopf: Codable, Identifiable, Equatable {
    let id: String
    var titel: String?
    var geaendert: String?
    var laeuft: Bool?
    var n: Int?
}

struct ChatListe: Codable { var chats: [ChatKopf] }

struct Schritt: Codable, Equatable {
    var art: String?
    var was: String?
}

struct Aenderung: Codable, Equatable {
    var nr: Int?
    var rel: String?
    var art: String?
    var plus: Int?
    var minus: Int?
    var zurueck: Bool?
}

struct Meta: Codable, Equatable {
    var dauerMs: Double?
    var ersteMs: Double?
    var schreibTokS: Double?
    var eingabe: Int?
    var ausgabe: Int?
}

struct Nachricht: Codable, Equatable {
    var rolle: String
    var text: String?
    var zeit: String?
    var schritte: [Schritt]?
    var denkt: Bool?
    var fehler: String?
    var meta: Meta?
    var aenderungen: [Aenderung]?

    var vonMir: Bool { rolle == "ich" }
}

struct Chat: Codable, Equatable {
    let id: String
    var titel: String?
    var nachrichten: [Nachricht]
    var laeuft: Bool?
    var geaendert: String?
}

struct Speicher: Codable, Equatable {
    var kiVram: Double?
    var frei: Double?
}

struct Modell: Codable, Equatable {
    var id: String?
    var name: String?
}

struct Stand: Codable, Equatable {
    var an: Bool?
    var zustand: String?
    var grund: String?
    var ausNachMin: Int?
    var ruhtSeitMin: Int?
    var modell: Modell?
    var speicher: Speicher?
}

struct Gesendet: Codable { var id: String }
struct Fehler: Codable { var fehler: String?; var grund: String? }
