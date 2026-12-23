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

## 21./22.12.2026 – Neural Engine in der Leistungsansicht (Karte 5AE364A4)

| Entscheidung | Grund |
|---|---|
| Anzeige nur an/aus („Active“/„Idle“) mit Verlauf, aus der öffentlichen IORegistry (`H11ANEIn`, `CurrentPowerState`). Beide Fassungen (L‑17). | Einziges Signal ohne Root und ohne Private API, das auf Core-ML-Last reagiert. Es ist keine Auslastung; die Oberfläche sagt das. |
| Keine Watt-Anzeige. | Nur über die private IOReport-Schnittstelle, kein Weg in den App Store. |
| Seite bleibt Englisch wie die ganze App. | Gemeinsame Texte („Not Available“, „Idle“) hätten Deutsch auf andere Seiten getragen. |
| Keine zweite Quelle (IOReport-Bandbreite) auf derselben Seite. | Zwei konkurrierende Werte. |
| Keine Bildschirmfotos im Repo: die sechs `neural-engine-*.png` und ihre Aufnahmezeilen in `screenshots.yml` sind entfernt. | Lino 22.12. (Frage 18136CB9): „Ohne Bilder abschließen: Funktion und Doku genügen“. Echte Aufnahmen hätten ein Fenster auf seinem Bildschirm geöffnet, die vorhandenen waren Montagen. |
