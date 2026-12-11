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

struct Zeile: Codable, Equatable {
    var t: String?      // " " gleich, "+" neu, "-" weg, "…" Lücke
    var z: String?
}

struct Aenderung: Codable, Equatable {
    var nr: Int?
    var rel: String?
    var art: String?
    var plus: Int?
    var minus: Int?
    var zeilen: [Zeile]?
    var zeit: String?
    /// Zeitpunkt des Zurücknehmens (die Zentrale schreibt ein Datum, früher evtl. true)
    var zurueck: String?

    init(nr: Int? = nil, rel: String? = nil, art: String? = nil, plus: Int? = nil, minus: Int? = nil, zeilen: [Zeile]? = nil, zeit: String? = nil, zurueck: String? = nil) {
        self.nr = nr; self.rel = rel; self.art = art; self.plus = plus; self.minus = minus; self.zeilen = zeilen; self.zeit = zeit; self.zurueck = zurueck
    }
    enum CodingKeys: String, CodingKey { case nr, rel, art, plus, minus, zeilen, zeit, zurueck }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        nr = try? c.decodeIfPresent(Int.self, forKey: .nr)
        rel = try? c.decodeIfPresent(String.self, forKey: .rel)
        art = try? c.decodeIfPresent(String.self, forKey: .art)
        plus = try? c.decodeIfPresent(Int.self, forKey: .plus)
        minus = try? c.decodeIfPresent(Int.self, forKey: .minus)
        zeilen = try? c.decodeIfPresent([Zeile].self, forKey: .zeilen)
        zeit = try? c.decodeIfPresent(String.self, forKey: .zeit)
        if let t = try? c.decodeIfPresent(String.self, forKey: .zurueck) { zurueck = t }
        else if let b = try? c.decodeIfPresent(Bool.self, forKey: .zurueck), b { zurueck = "ja" }
    }
    var istZurueck: Bool { zurueck != nil }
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
    var modelle: [Modell]?
    var stufen: [Int]?
    var speicher: Speicher?
    var fehler: String?
    var autoAus: String?
    /// Nur in der Antwort auf POST: Die KI schreibt gerade, erst nachfragen
    var frage: String?
}

struct Gesendet: Codable { var id: String }
struct Zurueck: Codable { var ok: Bool?; var nr: Int? }
struct Fehler: Codable { var fehler: String?; var grund: String? }
