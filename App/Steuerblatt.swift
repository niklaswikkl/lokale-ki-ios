// Steuerblatt (Konzept 2, Etappe 9): Tipp auf die Kapsel. Schalter, Ablauf, Werte, Modell, "Geht aus nach".
// Alles geht über POST /api/lokale-ki, die Zentrale fragt nach, wenn die KI gerade schreibt.
import SwiftUI

struct Steuerblatt: View {
    @Environment(Lage.self) private var lage
    @State private var wechsel: Modell?

    var body: some View {
        let s = lage.stand
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lokale KI").font(.system(size: 22, weight: .bold))
                        Text(s?.modell?.name ?? "Modell am PC").font(.footnote).foregroundStyle(F.leise)
                    }
                    Spacer()
                    if lage.schaltetGerade { ProgressView().padding(.trailing, 6) }
                    Toggle("", isOn: Binding(get: { s?.an == true }, set: { lage.schalte(["an": $0]) }))
                        .labelsHidden().tint(F.gruen).disabled(!lage.verbunden || s == nil || lage.schaltetGerade)
                }

                Ablauf(zustand: lage.verbunden ? (s?.an == true ? (s?.zustand ?? "aus") : "aus") : "")
                if let g = hinweis(s) { Text(g).font(.footnote).foregroundStyle(s?.zustand == "fehler" ? F.rot : F.leise) }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    Wert(titel: "Tempo", wert: lage.tempo.map { Format.zahl($0, stellen: 0) + " Tok/s" } ?? "–", farbe: F.text)
                    Wert(titel: "Grafikkarte", wert: (s?.speicher?.kiVram).map { $0 > 0 ? Format.zahl($0) + " GB" : "frei" } ?? "–", farbe: F.text)
                    Wert(titel: "RAM frei", wert: (s?.speicher?.frei).map { Format.zahl($0) + " GB" } ?? "–", farbe: (s?.speicher?.frei ?? 99) < 2 ? F.gelb : F.text)
                    Wert(titel: "Geht aus", wert: restzeit(s), farbe: F.text)
                }

                Abschnitt("Modell") {
                    ForEach(s?.modelle ?? (s?.modell.map { [$0] } ?? []), id: \.id) { m in
                        Button { if m.id != s?.modell?.id { if s?.an == true { wechsel = m } else { lage.schalte(["modell": m.id ?? ""]) } } } label: {
                            HStack {
                                Image(systemName: "cpu").foregroundStyle(F.silber)
                                Text(m.name ?? m.id ?? "?")
                                Spacer()
                                if m.id == s?.modell?.id { Image(systemName: "checkmark").foregroundStyle(F.gruen) }
                            }.padding(.horizontal, 14).frame(minHeight: 46).background(F.kasten2, in: RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(!lage.verbunden)
                    }
                    if (s?.modelle?.count ?? 0) < 2 { Text("Weitere Modelle kommen später dazu.").font(.footnote).foregroundStyle(F.leise) }
                }

                Abschnitt("Geht aus nach") {
                    Picker("", selection: Binding(get: { s?.ausNachMin ?? 30 }, set: { lage.schalte(["ausNachMin": $0]) })) {
                        ForEach(s?.stufen ?? [0, 15, 30, 60, 120], id: \.self) { Text(Format.stufe($0)).tag($0) }
                    }.pickerStyle(.segmented).disabled(!lage.verbunden || s == nil)
                    Text("Ohne Nutzung schaltet sie sich nach dieser Zeit aus und gibt den PC frei.").font(.footnote).foregroundStyle(F.leise)
                }

                Abschnitt("Dateien ändern") {
                    Label("Nur im Testordner AI-Village › Lokale-KI-Testordner. Jede Änderung steht im Chat, mit Unterschied und Zurücknehmen.", systemImage: "lock.shield")
                        .font(.footnote).foregroundStyle(F.leise)
                }
            }.padding(20)
        }
        .foregroundStyle(F.text)
        .confirmationDialog("Modell wechseln?", isPresented: Binding(get: { wechsel != nil }, set: { if !$0 { wechsel = nil } }), titleVisibility: .visible) {
            Button("Wechseln") { if let m = wechsel { lage.schalte(["modell": m.id ?? ""]) }; wechsel = nil }
        } message: { Text("Das laufende Modell geht aus, \(wechsel?.name ?? "das neue") lädt ca. 20 s.") }
        .task { await lage.ladeStand() }
    }

    private func hinweis(_ s: Stand?) -> String? {
        guard lage.verbunden, let s else { return "Zentrale nicht erreichbar. Schalten geht erst wieder mit Verbindung." }
        if s.an != true { return s.autoAus?.isEmpty == false ? "Von selbst aus: " + s.autoAus! : nil }
        switch s.zustand {
        case "pausiert": return "Pause: " + (s.grund ?? "Grafikkarte belegt") + ". Sie startet wieder, sobald die Grafikkarte frei ist."
        case "fehler": return s.fehler ?? s.grund ?? "Fehler beim Laden"
        case "laedt": return "Lädt das Modell, ca. 20 s."
        default: return nil
        }
    }
    private func restzeit(_ s: Stand?) -> String {
        guard let s, s.an == true else { return "–" }
        guard let aus = s.ausNachMin, aus > 0 else { return "nie" }
        if let r = s.ruhtSeitMin { return "in \(max(0, aus - r)) Min" }
        return "nach \(aus) Min"
    }
}

/// Aus → Lädt → Bereit, der aktuelle Schritt leuchtet
struct Ablauf: View {
    let zustand: String
    var body: some View {
        let schritte = [("aus", "Aus"), ("laedt", "Lädt"), ("bereit", "Bereit")]
        HStack(spacing: 6) {
            ForEach(Array(schritte.enumerated()), id: \.offset) { i, x in
                let aktiv = x.0 == zustand || (zustand == "stoppt" && x.0 == "aus")
                let farbe = aktiv ? (x.0 == "bereit" ? F.gruen : x.0 == "laedt" ? F.gelb : F.silber) : F.leise.opacity(0.5)
                HStack(spacing: 6) {
                    Circle().fill(farbe).frame(width: 8, height: 8)
                    Text(x.1).font(.system(size: 13.5, weight: aktiv ? .bold : .regular)).foregroundStyle(aktiv ? F.text : F.leise)
                }
                if i < schritte.count - 1 { Rectangle().fill(F.leise.opacity(0.3)).frame(height: 1).frame(maxWidth: .infinity) }
            }
            if zustand == "pausiert" || zustand == "fehler" {
                Text(zustand == "fehler" ? "Fehler" : "Pause").font(.system(size: 12, weight: .bold)).foregroundStyle(zustand == "fehler" ? F.rot : F.gelb)
                    .padding(.horizontal, 8).padding(.vertical, 3).background((zustand == "fehler" ? F.rot : F.gelb).opacity(0.14), in: Capsule())
            }
        }.padding(14).background(F.kasten2, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct Wert: View {
    let titel: String, wert: String, farbe: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titel).font(.system(size: 12, weight: .semibold)).foregroundStyle(F.leise)
            Text(wert).font(.system(size: 19, weight: .bold)).foregroundStyle(farbe).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(F.kasten2, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct Abschnitt<Inhalt: View>: View {
    let titel: String; let inhalt: Inhalt
    init(_ titel: String, @ViewBuilder inhalt: () -> Inhalt) { self.titel = titel; self.inhalt = inhalt() }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titel.uppercased()).font(.system(size: 12, weight: .semibold)).tracking(0.6).foregroundStyle(F.leise)
            inhalt
        }
    }
}
