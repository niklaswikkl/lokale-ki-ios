// Oberfläche nach Konzept 2 (Entwuerfe-iPhone-Lokale-KI, gewählt 11.12.2026): Chat zuerst, Kapsel mit Zustand unter dem Titel,
// Chats über ☰ als Blatt. Stil Frost Silber (AI-Village\Design.md) mit eigenen Werten.
import SwiftUI

enum F {
    static let grund = Color(red: 0.020, green: 0.024, blue: 0.027)        // #050607
    static let kasten = Color(red: 0.110, green: 0.114, blue: 0.125)       // #1c1d20
    static let kasten2 = Color(red: 0.165, green: 0.169, blue: 0.180)      // #2a2b2e
    static let text = Color(red: 0.953, green: 0.961, blue: 0.969)         // #f3f5f7
    static let leise = Color(red: 0.549, green: 0.569, blue: 0.600)        // #8c9199
    static let silber = Color(red: 0.788, green: 0.800, blue: 0.827)       // #c9ccd3
    static let ich = Color(red: 0.227, green: 0.235, blue: 0.255)          // #3a3c41
    static let gruen = Color(red: 0.545, green: 0.859, blue: 0.651)        // #8bdba6
    static let gelb = Color(red: 0.957, green: 0.784, blue: 0.416)         // #f4c86a
    static let rot = Color(red: 1.0, green: 0.561, blue: 0.502)            // #ff8f80
    static let silberVerlauf = LinearGradient(colors: [Color(red: 0.886, green: 0.894, blue: 0.914), Color(red: 0.725, green: 0.737, blue: 0.769)], startPoint: .top, endPoint: .bottom)
    static func ampel(_ a: Format.Ampel) -> Color { switch a { case .gruen: gruen; case .gelb: gelb; case .rot: rot; case .grau: leise } }
}

struct Hauptansicht: View {
    @Environment(Lage.self) private var lage
    var body: some View {
        ZStack {
            F.grund.ignoresSafeArea()
            if lage.angemeldet { ChatSeite() } else { Anmeldung() }
        }
        .foregroundStyle(F.text)
    }
}

// MARK: Anmeldung (einmal je iPhone)
struct Anmeldung: View {
    @Environment(Lage.self) private var lage
    @State private var adresse = Zentrale.standardAdresse
    @State private var passwort = ""
    @State private var laeuft = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Text("Lokale KI").font(.system(size: 34, weight: .heavy)).tracking(-0.6)
            Text("Einmal mit dem Passwort der Zentrale anmelden. Danach hat dieses iPhone seinen eigenen Schlüssel.").foregroundStyle(F.leise)
            Feld(titel: "Adresse der Zentrale", text: $adresse, geheim: false)
            Feld(titel: "Passwort", text: $passwort, geheim: true)
            if let m = lage.meldung { Text(m).font(.footnote).foregroundStyle(F.rot) }
            Button {
                laeuft = true
                Task { await lage.anmelden(adresse: adresse, passwort: passwort); laeuft = false }
            } label: {
                Text(laeuft ? "Meldet an …" : "Anmelden").font(.headline).foregroundStyle(Color(red: 0.067, green: 0.071, blue: 0.078))
                    .frame(maxWidth: .infinity, minHeight: 50).background(F.silberVerlauf, in: RoundedRectangle(cornerRadius: 12))
            }.disabled(passwort.isEmpty || laeuft)
            Spacer(); Spacer()
        }.padding(20)
    }
    struct Feld: View {
        let titel: String; @Binding var text: String; let geheim: Bool
        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text(titel).font(.footnote.weight(.semibold)).foregroundStyle(F.leise)
                Group { if geheim { SecureField("", text: $text) } else { TextField("", text: $text).keyboardType(.URL) } }
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(.horizontal, 14).frame(minHeight: 48).background(F.kasten, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}

// MARK: Chat
struct ChatSeite: View {
    @Environment(Lage.self) private var lage
    @State private var liste = false
    @State private var steuer = ProcessInfo.processInfo.arguments.contains("-blatt")
    @State private var eingabe = ""
    @FocusState private var fokus: Bool

    var body: some View {
        VStack(spacing: 0) {
            kopf
            Button { steuer = true } label: { Kapsel() }.buttonStyle(.plain).padding(.horizontal, 16).padding(.bottom, 6)
            if !lage.verbunden { OhneVerbindung() }
            ScrollViewReader { sv in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if lage.stand?.an == false { AusKarte() }
                        if let c = lage.chat {
                            ForEach(Array(c.nachrichten.enumerated()), id: \.offset) { i, n in
                                if n.vonMir, let z = Optional(Format.zeitZeile(n.zeit)), !z.isEmpty, zeigeZeit(c, i) {
                                    Text(z).font(.system(size: 12, weight: .medium)).foregroundStyle(F.leise).frame(maxWidth: .infinity).padding(.top, i == 0 ? 0 : 6)
                                }
                                Blase(n: n)
                            }
                        } else if lage.chatNeu || lage.chats.isEmpty {
                            Text("Neuer Chat. Frag etwas, die KI auf deinem PC liest im Claude-Ordner mit.").foregroundStyle(F.leise).padding(.top, 30)
                        }
                        Color.clear.frame(height: 1).id("ende")
                    }.padding(.horizontal, 16).padding(.top, 8)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: lage.chat) { _, _ in withAnimation(.easeOut(duration: 0.26)) { sv.scrollTo("ende", anchor: .bottom) } }
                .onAppear { sv.scrollTo("ende", anchor: .bottom) }
            }
            Eingabe(text: $eingabe, fokus: $fokus)
        }
        .overlay(alignment: .bottom) {
            if let m = lage.meldung, lage.angemeldet, lage.verbunden {
                Text(m).font(.footnote).padding(.horizontal, 14).padding(.vertical, 9)
                    .background(F.rot.opacity(0.16), in: Capsule()).padding(.bottom, 92)
                    .onTapGesture { lage.meldung = nil }
            }
        }
        .sheet(isPresented: $liste) { ChatListeBlatt(zu: { liste = false }).presentationDetents([.medium, .large]).presentationBackground(F.kasten) }
        .sheet(isPresented: $steuer) { Steuerblatt().presentationDetents([.medium, .large]).presentationBackground(F.kasten) }
        .alert("Lokale KI schreibt gerade", isPresented: Binding(get: { lage.frage != nil }, set: { if !$0 { lage.frage = nil } })) {
            Button("Trotzdem", role: .destructive) { if let f = lage.frage { lage.schalte(f.auftrag, sicher: true) }; lage.frage = nil }
            Button("Abbrechen", role: .cancel) { lage.frage = nil }
        } message: { Text(lage.frage?.text ?? "") }
    }

    /// Zeit über meiner Nachricht: beim ersten Mal und wenn seit der vorigen Nachricht über 10 Minuten vergangen sind
    private func zeigeZeit(_ c: Chat, _ i: Int) -> Bool {
        guard i > 0, let jetzt = c.nachrichten[i].zeit.flatMap(Format.datum), let vorher = c.nachrichten[i - 1].zeit.flatMap(Format.datum) else { return true }
        return jetzt.timeIntervalSince(vorher) > 600
    }

    private var kopf: some View {
        HStack {
            Button { liste = true } label: { Image(systemName: "line.3.horizontal").font(.system(size: 19, weight: .medium)).frame(width: 44, height: 44) }
            Spacer()
            Text(lage.chatNeu ? "Neuer Chat" : (lage.chat?.titel ?? "Lokale KI")).font(.system(size: 16, weight: .semibold)).lineLimit(1)
            Spacer()
            Button { lage.neuerChat(); fokus = true } label: { Image(systemName: "square.and.pencil").font(.system(size: 19, weight: .medium)).frame(width: 44, height: 44) }
        }.foregroundStyle(F.silber).padding(.horizontal, 6)
    }
}

struct Kapsel: View {
    @Environment(Lage.self) private var lage
    var body: some View {
        let k = Format.kapsel(lage.verbunden ? lage.stand : nil, tempo: lage.tempo)
        HStack(spacing: 7) {
            Circle().fill(F.ampel(k.farbe)).frame(width: 8, height: 8).shadow(color: F.ampel(k.farbe).opacity(0.5), radius: 3)
            Text(k.wort).fontWeight(.bold)
            if !k.rest.isEmpty { Text("· " + k.rest).foregroundStyle(F.leise).lineLimit(1) }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 14).frame(minHeight: 38)
        .background(F.kasten, in: Capsule())
    }
}

struct AusKarte: View {
    @Environment(Lage.self) private var lage
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "cpu").font(.system(size: 26)).foregroundStyle(F.silber)
            Text("Lokale KI ist aus").font(.headline)
            Text("Einschalten belegt ca. 15 GB Grafikkarte und 14 GB Arbeitsspeicher am PC. Bereit nach ca. 20 s, nach 30 Min ohne Nutzung geht sie wieder aus.")
                .font(.footnote).foregroundStyle(F.leise).multilineTextAlignment(.center)
            Button { lage.einschalten() } label: {
                Text("Einschalten").font(.headline).foregroundStyle(Color(red: 0.067, green: 0.071, blue: 0.078))
                    .frame(maxWidth: .infinity, minHeight: 46).background(F.silberVerlauf, in: RoundedRectangle(cornerRadius: 12))
            }
        }.padding(18).background(F.kasten, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct Blase: View {
    let n: Nachricht
    var body: some View {
        if n.vonMir {
            HStack { Spacer(minLength: 60); Text(n.text ?? "").padding(.horizontal, 14).padding(.vertical, 10).background(F.ich, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20)) }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array((n.schritte ?? []).enumerated()), id: \.offset) { _, s in
                    Label(s.was ?? "", systemImage: symbol(s.art)).font(.system(size: 13.5)).foregroundStyle(F.leise)
                }
                ForEach(Array((n.aenderungen ?? []).enumerated()), id: \.offset) { _, a in AenderungKarte(a: a) }
                if n.denkt == true && (n.text ?? "").isEmpty { Text("denkt …").foregroundStyle(F.leise).italic() }
                if let t = n.text, !t.isEmpty { AntwortText(text: t) }
                if let f = n.fehler { Text(f).font(.footnote).foregroundStyle(F.rot) }
                let m = Format.metaZeile(n.meta)
                if !m.isEmpty { Text(m).font(.system(size: 12)).foregroundStyle(F.leise) }
            }
        }
    }
    private func symbol(_ art: String?) -> String {
        switch art { case "lies": "doc.text"; case "suche": "magnifyingglass"; case "liste": "folder"; case "schreibt": "pencil"; case "gesperrt": "lock"; default: "circle" }
    }
}

func md(_ t: String) -> AttributedString {
    (try? AttributedString(markdown: t, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(t)
}

/// Mangel 2 aus Teil 1: Stichpunkte als echte Punkte mit hängender Einrückung statt "- "
struct AntwortText: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(Format.bloecke(text).enumerated()), id: \.offset) { _, b in
                switch b.art {
                case .leer: Color.clear.frame(height: 4)
                case .titel: Text(md(b.text)).font(.system(size: 16.5, weight: .bold)).padding(.top, 2)
                case .absatz: Text(md(b.text))
                case .punkt:
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(b.marke).foregroundStyle(F.silber).frame(minWidth: 12, alignment: .trailing)
                        Text(md(b.text)).frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(.leading, CGFloat(b.ebene) * 16)
                }
            }
        }.font(.system(size: 15.5)).textSelection(.enabled)
    }
}

/// Änderung der KI an einer Datei: aufklappen zeigt den Unterschied, "Zurücknehmen" stellt den Stand davor wieder her
struct AenderungKarte: View {
    @Environment(Lage.self) private var lage
    let a: Aenderung
    @State private var offen = ProcessInfo.processInfo.arguments.contains("-offen")
    @State private var sicher = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation(.easeOut(duration: 0.2)) { offen.toggle() } } label: {
                HStack {
                    Image(systemName: a.art == "neu" ? "doc.badge.plus" : "doc.text").foregroundStyle(F.silber)
                    Text(a.rel ?? "Datei").fontWeight(.semibold).strikethrough(a.istZurueck).lineLimit(1)
                    Spacer()
                    if a.istZurueck { Text("zurückgenommen").foregroundStyle(F.leise) }
                    else { Text("+\(a.plus ?? 0)").foregroundStyle(F.gruen); Text("−\(a.minus ?? 0)").foregroundStyle(F.rot) }
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(F.leise).rotationEffect(.degrees(offen ? 180 : 0))
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if offen {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array((a.zeilen ?? []).enumerated()), id: \.offset) { _, z in
                        let t = z.t ?? " "
                        Text(t == "…" ? "  …" : t + " " + (z.z ?? ""))
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(t == "+" ? F.gruen : t == "-" ? F.rot : F.leise)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 8).padding(.vertical, 1.5)
                            .background(t == "+" ? F.gruen.opacity(0.10) : t == "-" ? F.rot.opacity(0.10) : .clear)
                    }
                    if (a.zeilen ?? []).isEmpty { Text("Kein Unterschied gespeichert").font(.footnote).foregroundStyle(F.leise).padding(8) }
                }.background(F.grund.opacity(0.6), in: RoundedRectangle(cornerRadius: 8)).clipShape(RoundedRectangle(cornerRadius: 8))
                if !a.istZurueck, let nr = a.nr {
                    Button { sicher = true } label: {
                        Label("Zurücknehmen", systemImage: "arrow.uturn.backward").font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 40).background(F.kasten2, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .disabled(!lage.verbunden || lage.laeuft)
                    .confirmationDialog("Änderung an \(a.rel ?? "der Datei") zurücknehmen?", isPresented: $sicher, titleVisibility: .visible) {
                        Button("Zurücknehmen", role: .destructive) { lage.zuruecknehmen(nr) }
                    } message: { Text(a.art == "neu" ? "Die Datei wird wieder gelöscht." : "Die Datei bekommt den Stand von vorher.") }
                }
            }
        }.font(.system(size: 14)).padding(12).background(F.kasten, in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Gelber Streifen ohne Verbindung: zeigt, von wann die Kopie ist
struct OhneVerbindung: View {
    @Environment(Lage.self) private var lage
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
            Text("Keine Verbindung" + (lage.ablageZeit.map { " · Stand " + Format.uhr($0) } ?? "") + " · nur lesen").lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(.system(size: 13, weight: .medium)).foregroundStyle(F.gelb)
        .padding(.horizontal, 14).frame(minHeight: 34).background(F.gelb.opacity(0.12), in: Capsule())
        .padding(.horizontal, 16).padding(.bottom, 6)
    }
}

struct Eingabe: View {
    @Environment(Lage.self) private var lage
    @Binding var text: String
    var fokus: FocusState<Bool>.Binding
    var body: some View {
        let aus = !lage.bereit
        VStack(alignment: .leading, spacing: 8) {
            TextField(!lage.verbunden ? "Keine Verbindung, nur lesen" : aus ? "Lokale KI ist nicht bereit" : "Frag die lokale KI", text: $text, axis: .vertical)
                .lineLimit(1...6).focused(fokus).font(.system(size: 16)).disabled(aus)
            HStack(spacing: 8) {
                Label(lage.stand?.modell?.name ?? "Lokales Modell", systemImage: "cpu").font(.system(size: 13)).foregroundStyle(F.silber)
                    .padding(.horizontal, 11).padding(.vertical, 6).background(F.kasten2, in: Capsule())
                Spacer()
                if lage.laeuft {
                    Button { lage.stopp() } label: { RoundedRectangle(cornerRadius: 3).fill(Color.black).frame(width: 12, height: 12).frame(width: 36, height: 36).background(F.text, in: Circle()) }
                } else {
                    Button {
                        let t = text
                        Task { if await lage.sende(t) { text = "" } }
                    } label: {
                        Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundStyle(Color(red: 0.067, green: 0.071, blue: 0.078))
                            .frame(width: 36, height: 36).background(F.silberVerlauf, in: Circle())
                    }.disabled(aus || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || lage.sendetGerade).opacity(aus ? 0.4 : 1)
                }
            }
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.top, 12).padding(.bottom, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(fokus.wrappedValue ? F.silber.opacity(0.45) : .clear, lineWidth: 1.5))
        .padding(.horizontal, 10).padding(.bottom, 6)
    }
}

struct ChatListeBlatt: View {
    @Environment(Lage.self) private var lage
    let zu: () -> Void
    var body: some View {
        NavigationStack {
            List {
                ForEach(lage.chats) { c in
                    Button { lage.oeffne(c.id); zu() } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.titel ?? "Chat").fontWeight(.semibold).lineLimit(1)
                                if c.laeuft == true { Text("schreibt gerade …").font(.footnote).foregroundStyle(F.gruen) }
                            }
                            Spacer()
                            Text(Format.listenZeit(c.geaendert)).font(.footnote).foregroundStyle(F.leise)
                        }.foregroundStyle(F.text)
                    }
                    .listRowBackground(c.id == lage.chat?.id ? F.kasten2 : F.kasten)
                }
            }
            .scrollContentBackground(.hidden)
            .refreshable { await lage.ladeChats() }
            .navigationTitle("Chats")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button { lage.neuerChat(); zu() } label: { Image(systemName: "square.and.pencil") } }
                ToolbarItem(placement: .topBarLeading) { Menu { Button("Abmelden", role: .destructive) { lage.abmelden(); zu() } } label: { Image(systemName: "ellipsis.circle") } }
            }
        }
    }
}
