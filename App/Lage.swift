// Zustand der App: Chats, offener Chat, Stand der lokalen KI. Fragt die Zentrale regelmässig ab,
// damit Chats aus der App der Zentrale auch hier erscheinen (und umgekehrt, beide schreiben in denselben Verlauf am PC).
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
    private var schleife: Task<Void, Never>?

    init() {
        demo = ProcessInfo.processInfo.arguments.contains("-demo")
        angemeldet = demo || zentrale.angemeldet
        if demo { Demo.fuelle(self) }
    }

    /// Tempo der letzten Antwort im offenen Chat, für die Kapsel
    var tempo: Double? { chat?.nachrichten.last(where: { !$0.vonMir && ($0.meta?.schreibTokS ?? 0) > 0 })?.meta?.schreibTokS }
    var laeuft: Bool { chat?.laeuft == true }
    var bereit: Bool { stand?.an == true && stand?.zustand == "bereit" }

    func start() {
        guard !demo, schleife == nil else { return }
        schleife = Task { [weak self] in
            var takt = 0
            while !Task.isCancelled {
                guard let self else { return }
                if self.angemeldet {
                    if takt % 6 == 0 || self.stand?.zustand == "laedt" { await self.ladeStand() }
                    if takt % 6 == 0 { await self.ladeChats() }
                    if let id = self.chat?.id, self.laeuft || takt % 4 == 0 { await self.ladeChat(id) }
                }
                takt += 1
                try? await Task.sleep(nanoseconds: (self.laeuft ? 700 : 1000) * 1_000_000)
            }
        }
    }
    func halt() { schleife?.cancel(); schleife = nil }

    private func merke(_ e: Error) {
        if case ZentraleFehler.nichtAngemeldet = e { angemeldet = false; return }
        if case ZentraleFehler.netz = e { verbunden = false }
        meldung = e.localizedDescription
    }

    func ladeStand() async {
        if demo { return }
        do { stand = try await zentrale.stand(); verbunden = true } catch { if case ZentraleFehler.netz = error { stand = nil }; merke(error) }
    }
    func ladeChats() async {
        if demo { return }
        do {
            chats = try await zentrale.chats(); verbunden = true
            if chat == nil, !chatNeu, let erster = chats.first { await ladeChat(erster.id, wahl: true) }      // Konzept 2: öffnet im letzten Chat
        } catch { merke(error) }
    }
    func ladeChat(_ id: String, wahl: Bool = false) async {
        if wahl { gewaehlt = id }
        do { let c = try await zentrale.chat(id); if gewaehlt == c.id, chat != c { chat = c } } catch { merke(error) }
    }

    func oeffne(_ id: String) { chatNeu = false; Task { await ladeChat(id, wahl: true) } }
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
            chatNeu = false
            await ladeChat(id, wahl: true); await ladeChats()
            meldung = nil
            return true
        } catch { merke(error); return false }
    }
    func stopp() { guard let id = chat?.id else { return }; Task { try? await zentrale.stopp(id) } }
    func einschalten() {
        Task {
            do { try await zentrale.einschalten(); await ladeStand() } catch { merke(error) }
        }
    }
    func anmelden(adresse: String, passwort: String) async {
        do { try await zentrale.anmelden(adresse: adresse, passwort: passwort); angemeldet = true; meldung = nil; await ladeStand(); await ladeChats() }
        catch { meldung = error.localizedDescription }
    }
}

/// Demo-Daten für die Bilder aus dem Simulator (Start mit -demo 1), erfunden bis auf die Werte der Messung
enum Demo {
    @MainActor static func fuelle(_ l: Lage) {
        l.stand = Stand(an: true, zustand: "bereit", ausNachMin: 30, ruhtSeitMin: 6, modell: Modell(id: "qwen4-q4", name: "Qwen4 35B (Q4)"), speicher: Speicher(kiVram: 13.4, frei: 1.4))
        l.chats = [ChatKopf(id: "a1", titel: "Fire TV nach Update", geaendert: "2026-12-11T13:02:00.000Z"), ChatKopf(id: "a2", titel: "Dienstplan Dezember", geaendert: "2026-12-10T09:00:00.000Z"), ChatKopf(id: "a3", titel: "Einkaufsliste", geaendert: "2026-12-10T08:00:00.000Z")]
        l.chat = Chat(id: "a1", titel: "Fire TV nach Update", nachrichten: [
            Nachricht(rolle: "ich", text: "Was muss ich am Fire TV nach einem Update wieder einstellen?"),
            Nachricht(rolle: "ki", text: "Nach einem Update meist drei Dinge:\n\n- Projectivy wieder als Startseite setzen\n- Tasten-Remap prüfen, die Home-Taste springt oft zurück\n- Kacheln aus **Fire-TV › Kacheln** neu zuweisen",
                      schritte: [Schritt(art: "suche", was: "Sucht \"Update\" in Fire-TV"), Schritt(art: "lies", was: "Liest Projectivy-Launcher-Wissen.md")], meta: Meta(dauerMs: 32000, schreibTokS: 40.2)),
            Nachricht(rolle: "ich", text: "Setz Eier und Butter auf die Einkaufsliste im Testordner"),
            Nachricht(rolle: "ki", text: "Steht drauf.", schritte: [Schritt(art: "schreibt", was: "Ändert Einkaufsliste.md")], meta: Meta(dauerMs: 9000, schreibTokS: 41), aenderungen: [Aenderung(nr: 1, rel: "Einkaufsliste.md", art: "geaendert", plus: 2, minus: 0)])
        ], laeuft: false)
    }
}
