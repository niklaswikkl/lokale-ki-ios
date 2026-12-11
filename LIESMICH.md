# Lokale KI fürs iPhone

Stand: 11.12.2026. Etappen 8 und 9 aus `..\Etappen\lokale-ki.md` (Chat), Konzept 2 aus `..\Entwuerfe-iPhone-Lokale-KI\`.

## Was sie kann (Etappen 8 und 9)
- Chat mit dem lokalen Modell, dieselben Chats wie die App "Lokale KI" der Zentrale, in beide Richtungen (Verlauf liegt am PC in `~\.ai-village\lokale-ki\chats\`)
- Öffnet im letzten Chat, ☰ = Chats als Blatt (Ziehen lädt neu), Stift = neuer Chat, Kapsel unter dem Titel zeigt Zustand, Tempo, Grafikkarte, Restzeit
- Ist die KI aus: Karte mit "Einschalten". Läuft eine Antwort: Stopp-Knopf. Schritte, Änderungen an Dateien (Name, +/−) und die Zeile unter jeder Antwort wie in der Zentrale
- Tipp auf die Kapsel: Steuerblatt mit Schalter, Ablauf Aus/Lädt/Bereit, Tempo, Grafikkarte, RAM frei (gelb unter 2 GB), Modell wählen (POST `modell`, wechselt mit Neuladen), "Geht aus nach". Schreibt die KI gerade, fragt die App nach (`frage` aus der Zentrale, dann `sicher: true`)
- Änderungen an Dateien: Karte aufklappen zeigt den Unterschied, "Zurücknehmen" über `/api/lokale-ki/zurueck`. Ändern darf die KI nur im Testordner aus Etappe 5
- Ohne Verbindung: gelber Streifen "Keine Verbindung · Stand HH:MM · nur lesen", Liste und jeder geöffnete Chat liegen als Kopie in `Application Support/ablage/` (Abmelden löscht sie). Meldung "nicht erreichbar" verschwindet von selbst
- Antworten mit echten Stichpunkten (`Format.bloecke`), Uhrzeit über meinen Nachrichten (erste und nach 10 Min Pause), "erstes Wort" in der Zeile unter der Antwort. Die KI kennt Datum und Uhrzeit (`systemText` in `lokale-ki-chat.js`)

## Wie sie mit der Zentrale spricht
- Nur über die Zentrale, nie direkt mit dem Modell: `https://192.168.178.22:8443/api/lokale-ki/...` (zu Hause WLAN, unterwegs Tailscale, gleiche Adresse). Server-Teil nur in Etappe 9: `modell` im Schalter (`lokale-ki.js schalte`)
- Anmeldung einmal mit dem Passwort der Zentrale (`/api/login`), das Cookie `dorf` ist der eigene Schlüssel dieses iPhones (steht in `~\.ai-village\zugang.json` unter `geraete` mit `LokaleKI-iPhone`). Liegt in einer Datei der App, nicht im Schlüsselbund (LiveContainer)
- Vertrauen nur dem eigenen Stamm "AI-Village Dorf" (`App\Zertifikat.swift`, öffentliches Zertifikat, kein Schlüssel). Läuft `dorf.crt` ab (18.12.2027) oder kommt ein neuer Stamm: Datei neu erzeugen und neu bauen
- Abfragen: Stand alle 6 s, Chat-Liste alle 6 s, offener Chat alle 4 s, während einer Antwort alle 0,7 s, nur solange die App vorne ist

## Bauen
- Quellcode hier (SwiftUI, XcodeGen `project.yml`, iOS 17, iPhone und iPad), Git ausgelagert nach `~\.ai-village\git-lokale-ki-ios`
- Repo `niklaswikkl/lokale-ki-ios`, seit 11.12.2026 öffentlich (Niklas, Mac-Minuten frei, kein Geheimnis im Code, nie Passwort oder Schlüssel einchecken). Push auf `main` baut von selbst (Workflow "Bauen": Tests, IPA, Release `build-<n>`, Bild aus dem Simulator mit `-demo 1`)
- Ablauf: hier ändern, `git add -A; git commit -m "..."; git push` (Name und Mail: `niklaswikkl`, `niklaswikkl@users.noreply.github.com`), Stand: `~\.snus-werkzeug\gh\bin\gh.exe run list -R niklaswikkl/lokale-ki-ios`
- Runner `macos-15-intel`: am 11.12.2026 bekamen `macos-26` und `macos-latest` (arm64) wegen Engpass bei GitHub keinen Mac. Intel braucht ca. 15 Min statt 3. Später wieder `macos-latest` probieren
- Build 4 (11.12.2026): Tests grün, IPA 0,7 MB, per LocalSend ans iPhone geschickt
- Keine `.xcassets` im iCloud-Ordner, der Workflow baut das Icon aus `Grafik\icon.png` (Icon der App in der Zentrale)

## Aufs iPhone
- Läuft in LiveContainer (Plätze: SideStore, Snus, LiveContainer mit YouTube und dieser App). IPA laden: `gh release download build-<n> -R niklaswikkl/lokale-ki-ios -p LokaleKI.ipa`, dann `node ~\.ai-village\werkzeug\localsend-senden.js LokaleKI.ipa "Clean Onion"`, am iPhone in LiveContainer über + installieren
- Update: neue IPA genauso in LiveContainer installieren, Anmeldung bleibt
