// Texte für die Anzeige, ohne UI (getestet in Tests/KernTests.swift)
import Foundation

enum Format {
    /// Kapsel unter dem Titel: Zustand, Tempo, Grafikkarte, Restzeit. Wie der Streifen der App in der Zentrale
    static func kapsel(_ s: Stand?, tempo: Double?) -> (wort: String, rest: String, farbe: Ampel) {
        guard let s else { return ("Keine Verbindung", "Zentrale nicht erreichbar", .rot) }
        if s.an != true {
            return ("Aus", s.grund?.isEmpty == false ? s.grund! : "PC ist frei", .grau)
        }
        switch s.zustand ?? "" {
        case "bereit":
            var teile: [String] = []
            if let t = tempo, t > 0 { teile.append(zahl(t, stellen: 0) + " Tok/s") }
            if let v = s.speicher?.kiVram, v > 0 { teile.append(zahl(v) + " GB") }
            if let aus = s.ausNachMin, aus > 0, let ruht = s.ruhtSeitMin { teile.append("aus in \(max(0, aus - ruht)) Min") }
            return ("Bereit", teile.joined(separator: " · "), .gruen)
        case "laedt": return ("Lädt", "dauert ca. 20 s", .gelb)
        case "pausiert": return ("Pause", s.grund ?? "Grafikkarte belegt", .gelb)
        case "fehler": return ("Fehler", s.grund ?? "beim Laden", .rot)
        case "stoppt": return ("Geht aus", "", .grau)
        default: return (s.zustand ?? "?", "", .grau)
        }
    }

    enum Ampel { case gruen, gelb, rot, grau }

    /// Zeile unter einer Antwort: "32 s · 40 Tok/s · 0 % Wochenlimit"
    static func metaZeile(_ m: Meta?) -> String {
        guard let m else { return "" }
        var t: [String] = []
        if let d = m.dauerMs, d > 0 { t.append(sekunden(d)) }
        if let e = m.ersteMs, e > 0 { t.append("erstes Wort " + sekunden(e)) }
        if let s = m.schreibTokS, s > 0 { t.append(zahl(s, stellen: 0) + " Tok/s") }
        t.append("0 % Wochenlimit")
        return t.joined(separator: " · ")
    }

    static func sekunden(_ ms: Double) -> String {
        let s = ms / 1000
        if s < 10 { return zahl(s) + " s" }
        if s < 90 { return "\(Int(s.rounded())) s" }
        return "\(Int(s / 60)):" + String(format: "%02d", Int(s.rounded()) % 60) + " Min"
    }

    static func zahl(_ x: Double, stellen: Int = 1) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.minimumFractionDigits = stellen
        f.maximumFractionDigits = stellen
        return f.string(from: NSNumber(value: x)) ?? String(x)
    }

    /// Zeit in der Chat-Liste: heute Uhrzeit, gestern "Gestern", sonst Wochentag oder Datum
    static func listenZeit(_ iso: String?, jetzt: Date = Date()) -> String {
        guard let iso, let d = datum(iso) else { return "" }
        let k = Calendar(identifier: .gregorian)
        let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.timeZone = .current
        if k.isDate(d, inSameDayAs: jetzt) { f.dateFormat = "HH:mm"; return f.string(from: d) }
        if let g = k.date(byAdding: .day, value: -1, to: jetzt), k.isDate(d, inSameDayAs: g) { return "Gestern" }
        if jetzt.timeIntervalSince(d) < 6 * 86400 { f.dateFormat = "EE"; return f.string(from: d) }
        f.dateFormat = "dd.MM."; return f.string(from: d)
    }

    /// Zeile über einer Nachricht: "Heute 19:48", "Gestern 08:10", "Mo 07.12. 08:10"
    static func zeitZeile(_ iso: String?, jetzt: Date = Date()) -> String {
        guard let iso, let d = datum(iso) else { return "" }
        let k = Calendar(identifier: .gregorian)
        let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.timeZone = .current
        f.dateFormat = "HH:mm"; let uhr = f.string(from: d)
        if k.isDate(d, inSameDayAs: jetzt) { return "Heute " + uhr }
        if let g = k.date(byAdding: .day, value: -1, to: jetzt), k.isDate(d, inSameDayAs: g) { return "Gestern " + uhr }
        f.dateFormat = "EE dd.MM."; return f.string(from: d).replacingOccurrences(of: ".,", with: ".") + " " + uhr
    }

    /// Antworttext in Blöcke: Absatz, Stichpunkt (mit Einrückung) oder Überschrift. Markdown in der Zeile macht die Ansicht
    struct Block: Equatable { var art: Art; var text: String; var marke: String = ""; var ebene: Int = 0
        enum Art: Equatable { case absatz, punkt, titel, leer } }
    static func bloecke(_ text: String) -> [Block] {
        var aus: [Block] = []
        for roh in text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let einzug = roh.prefix(while: { $0 == " " || $0 == "\t" }).count
            let z = roh.trimmingCharacters(in: .whitespaces)
            if z.isEmpty { if aus.last?.art != .leer && !aus.isEmpty { aus.append(Block(art: .leer, text: "")) }; continue }
            if let r = z.range(of: #"^(#{1,6})\s+"#, options: .regularExpression) { aus.append(Block(art: .titel, text: String(z[r.upperBound...]))); continue }
            if let r = z.range(of: #"^[-*•+]\s+"#, options: .regularExpression) { aus.append(Block(art: .punkt, text: String(z[r.upperBound...]), marke: "•", ebene: min(einzug / 2, 3))); continue }
            if let r = z.range(of: #"^\d{1,3}[.)]\s+"#, options: .regularExpression) {
                aus.append(Block(art: .punkt, text: String(z[r.upperBound...]), marke: z[..<r.upperBound].trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ")", with: "."), ebene: min(einzug / 2, 3))); continue }
            aus.append(Block(art: .absatz, text: z))
        }
        if aus.last?.art == .leer { aus.removeLast() }
        return aus
    }

    static func uhr(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.timeZone = .current; f.dateFormat = "HH:mm"; return f.string(from: d)
    }

    /// Stufe für "Geht aus nach": 0 heisst nie
    static func stufe(_ min: Int) -> String { min == 0 ? "nie" : min < 60 ? "\(min) Min" : (min % 60 == 0 ? "\(min / 60) Std" : "\(min) Min") }

    static func datum(_ iso: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    }

    /// Cookie "dorf=<token>" aus der Antwort von /api/login
    static func token(ausSetCookie h: String?) -> String? {
        guard let h else { return nil }
        for teil in h.components(separatedBy: CharacterSet(charactersIn: ";,")) {
            let t = teil.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("dorf=") { let w = String(t.dropFirst(5)); return w.isEmpty ? nil : w }
        }
        return nil
    }
}
