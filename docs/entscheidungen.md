# Entscheidungen

Neue Entscheidungen unten anhängen: Datum, was, warum. Was ohne öffentliche Schnittstelle geht, steht
mit Begründung in [`TECHNICAL_LIMITATIONS.md`](../TECHNICAL_LIMITATIONS.md).

- **2026-12-22 · USB-Geschwindigkeit aus `UsbLinkSpeed`.** `USBSpeed` zählt anders als
  `Device Speed` (5 heißt 10 Gbit/s, nicht 20); daher standen 10er-Geräte als 20 Gbit/s da.
- **2026-12-22 · USB4/Thunderbolt stehen im USB-Gerätebaum, keine eigene Seite.** Jede Funktion gibt
  es genau einmal.
- **2026-12-22 · SMART über IOKit, nicht über `smartctl`.** Die App fragt keine Shell-Werkzeuge ab.
- **2026-12-22 · App-Store-Ausgabe zeigt einen Hinweis statt Temperatur/SMART.** Die Sandbox
  verweigert den Zugriff (L‑16).
- **2026-12-22 · Angeschlossene Geräte nur dann unter das Gehäuse hängen, wenn an dem Port genau eines
  hängt.** Bei Ketten sagt die Registry nicht, wohin sie gehören; dann stehen sie am Port.
- **2026-12-22 · Warn- und kritische Temperatur kommen aus den Angaben der Platte (WCTEMP/CCTEMP).**
  Keine eigenen Grenzwerte: nennt die Platte keine, steht „Not Available“.
- **2026-12-22 · Temperaturverlauf wie alle Diagramme (letzte 60 s).** Ein längerer Verlauf wäre eine
  zweite Diagrammart; gelesen wird weiter alle 10 s.

## 22.12.2026 – Updates in der App (Karte F891AA6C)

| Entscheidung | Grund |
|---|---|
| Sparkle 2 nur in der Direct-Fassung; die Store-Fassung wird in CI und vor jedem TestFlight-Upload darauf geprüft (`scripts/verify-edition.sh`). | Auftrag; der App Store aktualisiert selbst. |
| Appcast liegt am jeweils neuesten GitHub-Release (`releases/latest/download/appcast.xml`). `release-direct.sh` setzt das Release dafür auf „latest“, nicht „pre-release“. | Vorab-Versionen sind über diese Adresse unsichtbar; kein zweiter Ablageort nötig. |
| Appcast und Download sind EdDSA-signiert; der private Schlüssel liegt nur im Schlüsselbund (Konto `de.linolaske.PulseDeck`). | Öffentliches Repo. |
| Bei „automatisch installieren“ wird sofort installiert und neu gestartet, nicht erst beim Beenden. | Eine Menüleisten-App wird selten beendet. |
| Oberfläche der Einstellungen und des Update-Fensters bleibt Englisch wie die ganze App; Versionshinweise sind Deutsch. | Die App hat keine deutsche Sprachfassung; gemischte Sprachen wirken wie ein Fehler. |
| Kein zusätzlicher Menüpunkt „Check for Updates…“; nur Einstellungen → Updates. | Jede Funktion genau einmal. |
| Der Abschnitt „Updates“ unter General (Aktualisierungstakt der Anzeige) heißt jetzt „Refresh“. | Sonst zwei verschiedene „Updates“. |
| Ad-hoc signierte Release-Builds (CI-DMG, Screenshots, Profil) bauen ohne Hardened Runtime. | Sonst verweigert macOS das Laden von Sparkle und die App startet nicht; offizielle Builds (Developer ID) bleiben gehärtet. |
| Updater-Test läuft mit Wegwerf-Schlüssel und eigener Bundle-ID. | Ein installiertes PulseDeck und der echte Schlüssel bleiben unberührt. |
| Startprüfung `scripts/verify-launch.sh` vor jedem Teststart und im Release-Ablauf: erst Signatur (Team-ID, Library Validation), nur dann Start mit `--launch-check`, das vor jeder Oberfläche endet. | Der Ad-hoc-Testbau stürzte am 22.12. um 07:40 mit Absturzdialog ab („different Team IDs“). |
| Schalter „Hide Dock icon“ (Standard aus) in beiden Fassungen; nur `DockIcon.apply` setzt die Aktivierungsart. | Lino 22.12. 09:26. |
| Testkopien: einzeln, per LaunchServices gestartet (`open`), ohne Dock- und Menüleisten-Symbol (`hideDockIcon`, `hideMenuBarItemForTests`), danach beendet und gelöscht. | Direkt aus der Agenten-Sitzung gestartete Kopien blieben als tote Symbole im Dock. |
| Testläufe auf dem Mac nehmen nie den Fokus (`open -g`); Prüfungen, die nur mit sichtbaren Fenstern gehen, bleiben offen statt zu laufen. | Lino 22.12.: Testfenster stahlen den Maus-Fokus beim Arbeiten. |
| 23.12.: Volle Tests und Builds laufen auf GitHubs Macs bei jedem Branch-Push (pull_request nur für Forks), ohne Signierung und ohne Geheimnisse; je Branch bricht ein neuerer Push den alten Lauf ab. GitHub lässt je Konto höchstens 5 Mac-Jobs zugleich laufen. Am Mac nur noch die betroffenen Tests. Ersetzt „`ci.yml` nur bei pull_request und main“. | Lino 23.12., Karte 0395B3C8. |

## 24.12.2026 – HIG-Behebung (Karte 3C8316E3)

| Entscheidung | Grund |
|---|---|
| „Quit Process“ liegt auf ⌥⌘⌫ statt ⌥⌘Q. | ⌥⌘Q gehört macOS („Quit and Keep Windows“); ⌘⌫ löscht im Suchfeld Text. |
| Die sechs Bereiche stehen zusätzlich im Menü „View“ mit ⌘1–⌘6; die Werkzeugleiste bleibt bei Zeichen und bekommt Tooltips. | Keine Umgestaltung ohne Linos Bild-Freigabe. |
| Nebentexte nutzen eine eigene, dunklere Farbe (`TextPalette.secondary`) statt der Systemfarbe; auf der Auswahl bleibt die Systemfarbe. | Die Systemfarbe erreicht im Hellen nur etwa 3,9 : 1 (Soll 4,5 : 1). |
| USB: Gen 2×2 (20 Gbit/s) ist gestrichelt, Gen 2 durchgezogen. | Gleiches Grün war nicht unterscheidbar. |
| Bilder der Behebung kommen aus einem Aufnahme-Zweig (`brain/hig-fix-pulsedeck-shots`), der nicht nach `main` geht. | Wie bei der Prüfung: Mac schonen, keine privaten Daten. |
| Detailspalte (Traffic, Virtual Machines): angedockt nur ab 690 pt Seitenbreite. Darunter ist sie anfangs zu, ersetzt beim Öffnen die Seite und hat ein Schließen-Zeichen. Sie öffnet nur mit Auswahl (sonst ist der Knopf ausgegraut); in Traffic reicht der Zeilenklick, Schließen hebt dort die Auswahl auf. In Virtual Machines bleibt es bei Auswählen und Knopf, damit mehrere Maschinen gemeinsam steuerbar bleiben (25.12., Abnahme). | Die ausgeblendete Systemspalte reservierte Breite und schob im kleinsten Fenster die Seitenleiste aus dem Bild; darübergelegt verdeckte sie die Liste. |

## 22.12.2026 – Pflege-Runde

- **CI-Artefakte nur bei rotem Lauf, 3 Tage.** GitHub-Actions-Speicher war voll. Ausnahme: der
  Screenshot-Lauf mit `commit: false` lädt die Bilder weiter hoch, sie gäbe es sonst nirgends.

## 21./22.12.2026 – Neural Engine in der Leistungsansicht (Karte 5AE364A4)

| Entscheidung | Grund |
|---|---|
| Anzeige nur an/aus („Active“/„Idle“) mit Verlauf, aus der öffentlichen IORegistry (`H11ANEIn`, `CurrentPowerState`). Beide Fassungen (L‑17). | Einziges Signal ohne Root und ohne Private API, das auf Core-ML-Last reagiert. Es ist keine Auslastung; die Oberfläche sagt das. |
| Keine Watt-Anzeige. | Nur über die private IOReport-Schnittstelle, kein Weg in den App Store. |
| Seite bleibt Englisch wie die ganze App. | Gemeinsame Texte („Not Available“, „Idle“) hätten Deutsch auf andere Seiten getragen. |
| Keine zweite Quelle (IOReport-Bandbreite) auf derselben Seite. | Zwei konkurrierende Werte. |
| Keine Bildschirmfotos im Repo: die sechs `neural-engine-*.png` und ihre Aufnahmezeilen in `screenshots.yml` sind entfernt. | Lino 22.12. (Frage 18136CB9): „Ohne Bilder abschließen: Funktion und Doku genügen“. Echte Aufnahmen hätten ein Fenster auf seinem Bildschirm geöffnet, die vorhandenen waren Montagen. |

## 25.12.2026 – Neural-Engine-Bilder (Karte 5AE364A4)

| Entscheidung | Grund |
|---|---|
| Belegbilder der Neural-Engine-Seite gehen an die Karte, nicht ins Repo. Zustand ohne Neural Engine: Screenshot-Lauf auf GitHub; Leerlauf und Last: Aufnahme auf Linos Mac nur mit unsichtbarem Fenster ohne Fokus. | Linos Grund vom 22.12. (kein Fenster auf seinem Bildschirm, keine Montagen) gilt weiter; der Auftrag vom 25.12. verlangt Bilder, und der GitHub-Rechner hat keine Neural Engine. |

## 01.01.2027 – TestFlight-Erneuerung (f-4bb71ea8)

| Entscheidung | Grund |
|---|---|
| Der Erneuerungs-Build heißt 0.8.0 (2): Version wie in `project.pbxproj`, nur die Build-Nummer steigt (auf der Kommandozeile), obwohl der Code dem Release 0.9.0 entspricht. | Auftrag: „Build-Nummer hoch, sonst nichts ändern“. |
| Zustandsanzeigen (lädt, nicht verfügbar, leer, Akku, Laufwerkszustand) werden in `PulseDeckCore/Presentation/DisplayState.swift` entschieden; die Seiten schalten nur darauf. | Nachforderung Upload-Tor: je Anzeige ein Test für Erscheinen und Verschwinden; ein Oberflächen-Testziel gibt es nicht. |
| Verweigert die Sandbox die Prozessliste, meldet Traffic „nicht erlaubt“ mit Verweis auf die Direct-Ausgabe statt endlos zu laden. | Die Verweigerung ist dauerhaft. |
