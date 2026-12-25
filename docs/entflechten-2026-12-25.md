# Pflege-Runde PulseDeck, 25.12.2026

Karte 36C35640-5F90-4261-B3E4-1637ED7CE1E6. Ersetzt die Liste vom 22.12.; deren Befunde wurden am
heutigen `main` (`c43b8ab`) erneut gelesen. Nur gelesen (Entflechten-Analyse + Ponytail-Audit), kein
Programmcode geändert. Angenommene Last: eine Person an einem Mac.

Richtung der Abhängigkeiten: App → `PulseDeckTelemetry` → `PulseDeckCore`. Daran ist nichts zu ändern.

Die Karten sind noch **nicht** auf dem Board angelegt: Der Lauf hatte keinen Zugang zu Todolino, auch
die Dublettenprüfung dort steht aus.

## Aufräumkarten (höchstens 3, mit Vorrang)

### A1 · Container- und VM-Aktionen über einen Weg (zuerst)
- **Befund:** VMs führen Start/Stopp in `Features/VirtualMachines/VMActionController.swift` aus
  (gemeinsam, überlebt Seitenwechsel). Container haben eine zweite Lösung mit `@State busy`/`failure`
  in `Features/Containers/ContainersView.swift`. Wer während eines Stopps die Seite wechselt, sieht
  weder Spinner noch Fehlermeldung. Bei mehreren Containern bleibt nur die letzte Fehlermeldung. Die
  Knöpfe bleiben während der Aktion bedienbar.
- **Ziel:** Ein Aktions-Controller für beide; laufende Objekte werden übersprungen, Fehler gehen nicht
  verloren.
- **Test:** Aktion starten, Ansicht verwerfen, Fehler liefern → Fehler ist noch da; zweite Aktion auf
  demselben Objekt startet nicht; zwei Fehler → beide genannt.
- **Vorher:** PR #24 ändert `ContainersView.swift`.

### A2 · Herstellerbefehle an einer Stelle auswerten
- **Befund:** Vier Wege machen aus einem Befehlsergebnis einen Fehler: `multipassRun`
  (`MultipassVMAdapter.swift:85`), `podmanRun` (`PodmanVMAdapter.swift:74`, wortgleich),
  `VMProviderFiles.outcome` (`VMProviderFiles.swift:70`) und `VMCommandRunning.run(sequence:)`
  (`VMControl.swift:30`). Die Meldungen sehen je nach Programm anders aus.
- **Ziel:** Eine Funktion; `multipassRun`/`podmanRun` entfallen.
- **Test:** Fehlgeschlagener Befehl mit mehrzeiliger Ausgabe → für alle Programme dieselbe kurze
  Meldung; der zweite Befehl läuft nach einem Fehler nicht.

### A3 · Bereiche nur einmal definieren
- **Befund:** Dieselben sechs Bereiche stehen in `AppSection`, `SidebarNavigation.Entry`
  (`MainWindowView.swift`, zwei `switch`, fünf gleiche `Label`-Blöcke), `ObservationState.Section`
  (`SamplingDemand.swift`) und in der Übersetzung in `AppState.samplingPolicy`.
- **Ziel:** `AppSection` im Core, `Entry` = `.performance(item)` oder `.section(AppSection)`.
- **Test:** Für jeden Fall von `AppSection` liefert `SamplingDemand` die erwartete Nachfrage.

## Fehlerkarten (höchstens 3, direkt mit Test baubar)

### F1 · Ein langsames Programm friert alle Werte ein
- **Befund:** `MonitoringEngine.sampleOnce` gibt den Messwert erst aus, wenn **alle** Sammler fertig
  sind. `VMMonitor` wartet dabei auf `multipass list` (bis 20 s, plus bis 30 s für `info`),
  `ContainerMonitor` fragt Container nacheinander ab (je bis 2 s). Solange stehen auf der VM- oder
  Container-Seite auch CPU, Speicher und die Anzeige in der Menüleiste still.
- **Ziel:** Langsame Abfragen laufen nebenher; bis dahin gilt die letzte Liste.
- **Test:** Sammler, der nie antwortet, in die Engine geben → Schnappschüsse mit CPU kommen weiter.

### F2 · Nach Start/Stopp zeigt die VM-Liste den alten Zustand (neu)
- **Befund:** `VMMonitor` listet Multipass und Anka nur alle 10 s, Parallels und OrbStack alle 5 s
  (`minimumListInterval`). Eine Aktion (`VMActionController` → `VMControl`) verwirft diese Liste nicht.
  Der Spinner verschwindet, die Zeile zeigt weiter „läuft“, „Stop“ ist wieder bedienbar; ein zweiter
  Klick liefert eine Fehlermeldung.
- **Ziel:** Nach jeder Aktion und Änderung wird das betroffene Programm beim nächsten Takt neu gelistet.
- **Test:** Adapter-Attrappe mit 10 s Intervall: Aktion ausführen → nächste Abfrage zeigt den neuen
  Zustand.

### F3 · Container-Fehler zeigen Rohdaten
- **Befund:** `ContainerControl.perform` reicht den Antworttext von Docker unverändert durch: Im
  Hinweisfenster steht `{"message":"…"}`, bei Zeitüberschreitung `receive(35)`. Die Grenze von 30 s
  liegt unter längeren Stopp-Fristen; Docker arbeitet weiter, PulseDeck meldet „fehlgeschlagen“.
- **Ziel:** Nur der Text aus `message`; Zeitüberschreitung als verständlicher Satz („läuft noch“).
- **Test:** Antwort 500 mit JSON → Klartext; Zeitüberschreitung → eigener Satz, kein `receive(`.

## Vorschlag (größere Funktion, erst Linos Ja)

Frage für „Linos Ideen“, vorher prüfen, ob es sie gibt oder sie abgelehnt wurde und ob dort schon drei
Vorschläge warten:

> Soll PulseDeck sich melden, wenn etwas aus dem Ruder läuft (Platte fast voll, Rechner zu heiß,
> Arbeitsspeicher knapp)? Heute sieht man das nur, wenn man gerade hinschaut.

## Später (keine Karte)

- **Liegengebliebener Colima-Socket verdeckt Docker Desktop** (F3 vom 22.12., gilt noch):
  `DockerEngine.discover()` nimmt die erste vorhandene Socket-Datei; lehnt sie die Verbindung ab, wird
  kein weiterer probiert. Nächste Fehlerkarte, sobald Platz ist. Test: zwei Sockets, der erste ohne
  Zuhörer → Liste kommt vom zweiten.
- **VMs verschwinden, wenn die Abfrage scheitert** (neu): Multipass und Anka liefern bei Fehler oder
  Zeitüberschreitung eine leere Liste ohne Hinweis. Ziel wäre: letzte Liste behalten und das sagen.
- `shrink:` `GeoIPDatabaseBuilder.swift` wird nur von Tests benutzt (die echte Datei schreibt
  `scripts/build-geoip.py`); gehört ins Testziel statt in die App.
- `delete:` achtmal doppelt hintereinander `.foregroundStyle(.readableSecondary)` in
  `SettingsView.swift`; beim nächsten Ändern der Datei mitnehmen (PR #24 ist offen).

## Nicht geprüft

Parser der einzelnen VM-Programme, NStat-Dekoder, Thermik- und Sensor-Lesen, Diagramme, Git-Historie
auf gemeinsam geänderte Dateien. Nichts gestartet oder auf dem Mac angesehen (hell/dunkel offen). Alle
Befunde stammen aus dem Lesen des Codes.
