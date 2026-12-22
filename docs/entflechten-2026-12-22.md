# Pflege-Runde PulseDeck, 22.12.2026

Nur gelesen (Entflechten-Analyse + Ponytail-Audit). Angenommene Last: eine Person an einem Mac.
Am Programmcode ist nichts geändert. Geändert wurden nur die CI-Workflows (Artefakt-Regel).

## Aufräumkarten

### A1 · Container- und VM-Aktionen über einen Weg (zuerst)
- **Befund:** VMs führen Start/Stopp in `Features/VirtualMachines/VMActionController.swift` aus
  (gemeinsam, überlebt Seitenwechsel). Container haben eine zweite Lösung in
  `Features/Containers/ContainersView.swift:13-14,215-231` mit `@State`. Wer während eines Stopps die
  Seite wechselt, sieht weder Spinner noch Fehlermeldung. Bei mehreren Containern bleibt nur die letzte
  Fehlermeldung stehen. Die Knöpfe bleiben während der Aktion bedienbar.
- **Ziel:** Ein Aktions-Controller für beide; laufende Objekte werden übersprungen, Fehler gehen nicht verloren.
- **Test:** Aktion starten, Ansicht verwerfen, Fehler liefern → Fehler ist noch da; zweite Aktion auf
  demselben Objekt wird nicht gestartet; zwei Fehler → beide genannt.

### A2 · Herstellerbefehle an einer Stelle auswerten
- **Befund:** Vier Wege machen aus einem Befehlsergebnis einen Fehler: `multipassRun`
  (`MultipassVMAdapter.swift:85`), `podmanRun` (`PodmanVMAdapter.swift:74`, wortgleich),
  `VMProviderFiles.outcome` und `VMCommandRunning.run(sequence:)` (`VMControl.swift`). Die Meldungen
  sehen je nach Programm anders aus (ganze Ausgabe, 600 Zeichen, letzte Zeile).
- **Ziel:** Eine Funktion; `multipassRun`/`podmanRun` entfallen.
- **Test:** Fehlgeschlagener Befehl mit mehrzeiliger Ausgabe → für alle Programme dieselbe kurze Meldung;
  zweiter Befehl läuft nach Fehler nicht.

### A3 · Bereiche nur einmal definieren
- **Befund:** Dieselben sechs Bereiche stehen in `AppSection`, `SidebarNavigation.Entry`
  (`MainWindowView.swift`, zwei `switch` und fünf gleiche `Label`-Blöcke), `ObservationState.Section`
  (`SamplingDemand.swift`) samt Übersetzung in `AppState.samplingPolicy`. Ein neuer Bereich braucht
  Änderungen an rund acht Stellen.
- **Ziel:** `AppSection` im Core, `Entry` = `.performance(item)` oder `.section(AppSection)`.
- **Test:** Für jeden Fall von `AppSection` liefert `SamplingDemand` die erwartete Nachfrage.

## Fehlerkarten (direkt mit Test baubar)

### F1 · Container-Fehler zeigen Rohdaten
- **Befund:** `ContainerMonitor.swift` (`ContainerControl.perform`) reicht den Antworttext von Docker
  unverändert durch: Im Hinweisfenster steht `{"message":"…"}`. Bei Zeitüberschreitung steht dort
  `receive(35)`. Die Grenze von 30 s liegt unter einer längeren Stopp-Frist eines Containers; Docker
  arbeitet dann weiter, PulseDeck meldet „fehlgeschlagen“.
- **Ziel:** Nur den Text aus `message`; Zeitüberschreitung als verständlicher Satz („läuft noch“).
- **Test:** Antwort 500 mit JSON → Klartext; Zeitüberschreitung → eigener Satz, kein `receive(`.

### F2 · Ein langsames Programm friert alle Werte ein
- **Befund:** `MonitoringEngine.sampleOnce` gibt den Messwert erst aus, wenn **alle** Sammler fertig sind.
  `VMMonitor` wartet dabei auf Befehle wie `multipass list` (bis 20 s, plus bis 30 s je Maschine),
  `ContainerMonitor` fragt Container nacheinander ab (je bis 2 s). Hängt eines, stehen auf der VM- oder
  Container-Seite auch CPU, Speicher und die Anzeige in der Menüleiste still.
- **Ziel:** Langsame Abfragen laufen nebenher; bis dahin gilt die letzte Liste.
- **Test:** Sammler, der nie antwortet, in die Engine geben → Schnappschüsse mit CPU kommen weiter im Takt.

### F3 · Liegengebliebener Colima-Socket verdeckt Docker Desktop
- **Befund:** `DockerEngine.discover()` nimmt die erste vorhandene Socket-Datei (Colima zuerst). Antwortet
  sie nicht, meldet `ContainerMonitor.sample` „No running Docker engine was found“ und probiert keinen
  weiteren Socket, auch wenn Docker Desktop läuft.
- **Ziel:** Bei abgelehnter Verbindung den nächsten Kandidaten nehmen.
- **Test:** Zwei Sockets, der erste ohne Zuhörer → Liste kommt vom zweiten.

## Nicht geprüft
Parser der einzelnen VM-Programme, NStat-Dekoder, GeoIP, Thermik- und Sensor-Lesen, Diagramme. Nichts
gestartet oder auf dem Mac angesehen (hell/dunkel offen). Alle Befunde stammen aus dem Lesen des Codes.
