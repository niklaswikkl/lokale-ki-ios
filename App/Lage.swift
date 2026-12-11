// Zustand der App: Chats, offener Chat, Stand der lokalen KI. Fragt die Zentrale regelmässig ab,
// damit Chats aus der App der Zentrale auch hier erscheinen (und umgekehrt, beide schreiben in denselben Verlauf am PC).
// Ohne Verbindung zeigt sie die letzte Kopie aus der Ablage (nur lesen).
import Foundation
import Observation

@MainActor @Observable
final class Lage {
    let zentrale = Zentrale()
    let demo: Bool
    var angemeldet: Bool
    var chats: [ChatKopf] = []
    var chat: Chat?
    var stand: Stand?
    var meldung: String?
    var sendetGerade = false
    var verbunden = true
    /// Rückfrage der Zentrale ("schreibt gerade, trotzdem?") mit dem Auftrag, der dann mit sicher: true nochmal geht
    var frage: Rueckfrage?
    var schaltetGerade = false
    /// Stand der Kopie, wenn ohne Verbindung
    var ablageZeit: Date?
    private var meldungIstNetz = false
    private var schleife: Task<Void, Never>?

    struct Rueckfrage { var text: String; var auftrag: [String: Any] }

    init() {
        demo = ProcessInfo.processInfo.arguments.contains("-demo")
        angemeldet = demo || zentrale.angemeldet
        if demo { Demo.fuelle(self); return }
        if angemeldet {                                       // sofort die letzte Kopie zeigen, die Zentrale ersetzt sie gleich
            chats = Ablage.chats()
            if let s = Ablage.stand { ablageZeit = s.zeit; if let id = s.offen { chat = Ablage.chat(id); gewaehlt = id } }
        }
    }

    /// Tempo der letzten Antwort im offenen Chat, für die Kapsel
    var tempo: Double? { chat?.nachrichten.last(where: { !$0.vonMir && ($0.meta?.schreibTokS ?? 0) > 0 })?.meta?.schreibTokS }
    var laeuft: Bool { verbunden && chat?.laeuft == true }
    var bereit: Bool { verbunden && stand?.an == true && stand?.zustand == "bereit" }

    func start() {
        guard !demo, schleife == nil else { return }
        schleife = Task { [weak self] in
            var takt = 0
            while !Task.isCancelled {
                guard let self else { return }
                if self.angemeldet {
                    if takt % 6 == 0 || self.stand?.zustand == "laedt" || self.stand?.zustand == "stoppt" { await self.ladeStand() }
                    if takt % 6 == 0 { await self.ladeChats() }
                    if let id = self.chat?.id, self.laeuft || takt % 4 == 0 { await self.ladeChat(id) }
                }
                takt += 1
                try? await Task.sleep(nanoseconds: (self.laeuft ? 700 : 1000) * 1_000_000)
            }
        }
    }
    func halt() { schleife?.cancel(); schleife = nil }

    // Mangel 1 aus Teil 1: Die Meldung "nicht erreichbar" verschwindet von selbst, sobald die Zentrale wieder antwortet
    private func gut() {
        verbunden = true; ablageZeit = nil
        if meldungIstNetz { meldung = nil; meldungIstNetz = false }
    }
    private func merke(_ e: Error) {
        if case ZentraleFehler.nichtAngemeldet = e { angemeldet = false; return }
        if case ZentraleFehler.netz = e {
            if verbunden { ablageZeit = Ablage.stand?.zeit }
            verbunden = false; meldungIstNetz = true
        } else { meldungIstNetz = false }
        meldung = e.localizedDescription
    }

    func ladeStand() async {
        if demo { return }
        do { stand = try await zentrale.stand(); gut() } catch { if case ZentraleFehler.netz = error { stand = nil }; merke(error) }
    }
    func ladeChats() async {
        if demo { return }
        do {
            let c = try await zentrale.chats(); gut()
            if c != chats { chats = c }
            Ablage.merke(chats: c)
            if chat == nil, !chatNeu, let erster = chats.first { await ladeChat(erster.id, wahl: true) }      // Konzept 2: öffnet im letzten Chat
        } catch { merke(error) }
    }
    func ladeChat(_ id: String, wahl: Bool = false) async {
        if wahl { gewaehlt = id }
        if demo { return }
        do {
            let c = try await zentrale.chat(id); gut()
            if c.laeuft != true { Ablage.merke(chat: c) }
            if gewaehlt == c.id, chat != c { chat = c }
        } catch {
            if case ZentraleFehler.netz = error, gewaehlt == id, chat?.id != id, let k = Ablage.chat(id) { chat = k }
            merke(error)
        }
    }

    func oeffne(_ id: String) {
        chatNeu = false
        if !verbunden, let k = Ablage.chat(id) { gewaehlt = id; chat = k }
        Task { await ladeChat(id, wahl: true) }
    }
    private var gewaehlt: String?
    func neuerChat() { chat = nil; gewaehlt = nil; chatNeu = true }
    var chatNeu = false

    func sende(_ text: String) async -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !sendetGerade else { return false }
        if demo { return true }
        sendetGerade = true; defer { sendetGerade = false }
        do {
            let id = try await zentrale.sende(t, id: chatNeu ? nil : chat?.id)
            chatNeu = false; gut()
            await ladeChat(id, wahl: true); await ladeChats()
            return true
        } catch { merke(error); return false }
    }
    func stopp() { guard let id = chat?.id else { return }; Task { try? await zentrale.stopp(id) } }

    // MARK: Steuern (Etappe 9)
    func einschalten() { schalte(["an": true]) }
    func schalte(_ auftrag: [String: Any], sicher: Bool = false) {
        if demo { return }
        var b = auftrag; if sicher { b["sicher"] = true }
        schaltetGerade = true
        Task {
            defer { schaltetGerade = false }
            do {
                var s = try await zentrale.schalte(b); gut()
                if let f = s.frage, !sicher { frage = Rueckfrage(text: f, auftrag: auftrag) }
                s.frage = nil; stand = s
            } catch { merke(error) }
        }
    }
    func zuruecknehmen(_ nr: Int) {
        guard let id = chat?.id, !demo else { return }
        Task {
            do { try await zentrale.zuruecknehmen(id, nr: nr); gut(); await ladeChat(id) } catch { merke(error) }
        }
    }

    func anmelden(adresse: String, passwort: String) async {
        do { try await zentrale.anmelden(adresse: adresse, passwort: passwort); angemeldet = true; meldung = nil; await ladeStand(); await ladeChats() }
        catch { meldung = error.localizedDescription }
    }
    func abmelden() { zentrale.abmelden(); Ablage.leeren(); chats = []; chat = nil; stand = nil; angemeldet = false }
}

/// Demo-Daten für die Bilder aus dem Simulator (Start mit -demo 1, dazu -blatt 1 für das Steuerblatt), erfunden bis auf die Werte der Messung
enum Demo {
    @MainActor static func fuelle(_ l: Lage) {
        let modell = Modell(id: "qwen4-q4", name: "Qwen4 35B (Q4)")
        l.stand = Stand(an: true, zustand: "bereit", ausNachMin: 30, ruhtSeitMin: 6, modell: modell, modelle: [modell], stufen: [0, 15, 30, 60, 120], speicher: Speicher(kiVram: 13.4, frei: 1.4))
        let heute = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-600))
        l.chats = [ChatKopf(id: "a1", titel: "Fire TV nach Update", geaendert: heute), ChatKopf(id: "a2", titel: "Dienstplan Dezember", geaendert: "2026-12-10T09:00:00.000Z"), ChatKopf(id: "a3", titel: "Einkaufsliste", geaendert: "2026-12-10T08:00:00.000Z")]
        l.chat = Chat(id: "a1", titel: "Fire TV nach Update", nachrichten: [
            Nachricht(rolle: "ich", text: "Was muss ich am Fire TV nach einem Update wieder einstellen?", zeit: heute),
            Nachricht(rolle: "ki", text: "Nach einem Update meist drei Dinge:\n\n- Projectivy wieder als Startseite setzen\n- Tasten-Remap prüfen, die Home-Taste springt oft zurück\n- Kacheln aus **Fire-TV › Kacheln** neu zuweisen", zeit: heute,
                      schritte: [Schritt(art: "suche", was: "Sucht \"Update\" in Fire-TV"), Schritt(art: "lies", was: "Liest Projectivy-Launcher-Wissen.md")], meta: Meta(dauerMs: 32000, ersteMs: 4100, schreibTokS: 40.2)),
            Nachricht(rolle: "ich", text: "Setz Eier und Butter auf die Einkaufsliste im Testordner", zeit: heute),
            Nachricht(rolle: "ki", text: "Steht drauf.", zeit: heute, schritte: [Schritt(art: "schreibt", was: "Ändert Einkaufsliste.md")], meta: Meta(dauerMs: 9000, ersteMs: 2300, schreibTokS: 41),
                      aenderungen: [Aenderung(nr: 1, rel: "Einkaufsliste.md", art: "geaendert", plus: 2, minus: 0, zeilen: [Zeile(t: " ", z: "- Milch"), Zeile(t: " ", z: "- Brot"), Zeile(t: "+", z: "- Eier"), Zeile(t: "+", z: "- Butter")])])
        ], laeuft: false)
    }
}
