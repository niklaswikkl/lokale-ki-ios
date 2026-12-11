import XCTest

final class KernTests: XCTestCase {
    func testChatAusZentrale() throws {
        let json = """
        {"id":"mxj4rrs7m5h3","titel":"Welche Projekte?","erstellt":"2026-12-11T15:18:18.727Z","modell":"qwen4-q4","laeuft":false,
         "nachrichten":[{"rolle":"ich","text":"Welche Projekte?","zeit":"2026-12-11T15:18:18.727Z"},
          {"rolle":"ki","text":"Im Ordner **AI-Village** ...","schritte":[{"art":"liste","was":"Schaut in den Claude-Ordner"}],"denkt":false,
           "meta":{"dauerMs":12279,"ersteMs":5099,"eingabe":1442,"wieder":637,"ausgabe":263,"schreibTokS":45.2,"lesTokS":125,"treffer":84},
           "aenderungen":[{"nr":1,"rel":"Einkaufsliste.md","art":"geaendert","plus":2,"minus":0,"zeilen":[],"nachher":"x"}],"neuesFeld":42}],
         "geaendert":"2026-12-11T15:18:31.007Z"}
        """
        let c = try JSONDecoder().decode(Chat.self, from: Data(json.utf8))
        XCTAssertEqual(c.nachrichten.count, 2)
        XCTAssertTrue(c.nachrichten[0].vonMir)
        XCTAssertEqual(c.nachrichten[1].schritte?.first?.was, "Schaut in den Claude-Ordner")
        XCTAssertEqual(c.nachrichten[1].aenderungen?.first?.plus, 2)
        XCTAssertEqual(Format.metaZeile(c.nachrichten[1].meta), "12 s · erstes Wort 5,1 s · 45 Tok/s · 0 % Wochenlimit")
    }

    func testKapsel() throws {
        let s = try JSONDecoder().decode(Stand.self, from: Data("""
        {"an":true,"zustand":"bereit","ausNachMin":30,"ruhtSeitMin":6,"modell":{"id":"qwen4-q4","name":"Qwen4 35B (Q4)"},"speicher":{"kiVram":13.4,"frei":1.4},"stufen":[15,30]}
        """.utf8))
        let k = Format.kapsel(s, tempo: 40.2)
        XCTAssertEqual(k.wort, "Bereit")
        XCTAssertEqual(k.rest, "40 Tok/s · 13,4 GB · aus in 24 Min")
        XCTAssertEqual(Format.kapsel(Stand(an: false, zustand: "aus"), tempo: nil).wort, "Aus")
        XCTAssertEqual(Format.kapsel(nil, tempo: nil).wort, "Keine Verbindung")
    }

    func testToken() {
        XCTAssertEqual(Format.token(ausSetCookie: "dorf=abc123; HttpOnly; SameSite=Strict; Path=/; Max-Age=31536000"), "abc123")
        XCTAssertNil(Format.token(ausSetCookie: "anders=1"))
    }

    func testListenZeit() {
        let jetzt = Format.datum("2026-12-11T18:00:00.000Z")!
        XCTAssertEqual(Format.listenZeit("2026-12-10T12:00:00.000Z", jetzt: jetzt), "Gestern")
        XCTAssertEqual(Format.listenZeit("2026-11-01T12:00:00.000Z", jetzt: jetzt), "01.11.")
    }

    func testSekunden() {
        XCTAssertEqual(Format.sekunden(3300), "3,3 s")
        XCTAssertEqual(Format.sekunden(98000), "1:38 Min")
    }

    func testAenderungZurueckUndZeilen() throws {
        let j = """
        [{"nr":1,"rel":"a.md","art":"geaendert","plus":1,"minus":1,"zeilen":[{"t":"-","z":"alt"},{"t":"+","z":"neu"},{"t":"…","z":""}],"zurueck":"2026-12-11T15:20:00.000Z"},
         {"nr":2,"rel":"b.md","zurueck":true},{"nr":3,"rel":"c.md"}]
        """
        let a = try JSONDecoder().decode([Aenderung].self, from: Data(j.utf8))
        XCTAssertTrue(a[0].istZurueck); XCTAssertTrue(a[1].istZurueck); XCTAssertFalse(a[2].istZurueck)
        XCTAssertEqual(a[0].zeilen?.map { $0.t ?? "" }, ["-", "+", "…"])
    }

    func testStandMitModellenUndFrage() throws {
        let s = try JSONDecoder().decode(Stand.self, from: Data("""
        {"an":true,"zustand":"bereit","stufen":[0,15,30,60,120],"modelle":[{"id":"qwen4-q4","name":"Qwen4 35B (Q4)"}],"frage":"Trotzdem ausschalten?","seit":"x","pid":3}
        """.utf8))
        XCTAssertEqual(s.stufen, [0, 15, 30, 60, 120]); XCTAssertEqual(s.modelle?.first?.id, "qwen4-q4"); XCTAssertEqual(s.frage, "Trotzdem ausschalten?")
    }

    func testBloecke() {
        let b = Format.bloecke("Drei Dinge:\n\n- Erstens **fett**\n  - Unterpunkt\n2) Zwei\n## Titel\nEnde")
        XCTAssertEqual(b.map { $0.art }, [.absatz, .leer, .punkt, .punkt, .punkt, .titel, .absatz])
        XCTAssertEqual(b[2].text, "Erstens **fett**"); XCTAssertEqual(b[2].marke, "•")
        XCTAssertEqual(b[3].ebene, 1); XCTAssertEqual(b[4].marke, "2."); XCTAssertEqual(b[5].text, "Titel")
    }

    func testZeitZeile() {
        let jetzt = Format.datum("2026-12-11T18:00:00.000Z")!
        XCTAssertTrue(Format.zeitZeile("2026-12-11T17:00:00.000Z", jetzt: jetzt).hasPrefix("Heute "))
        XCTAssertTrue(Format.zeitZeile("2026-12-10T12:00:00.000Z", jetzt: jetzt).hasPrefix("Gestern "))
        XCTAssertEqual(Format.zeitZeile(nil), "")
    }
}
