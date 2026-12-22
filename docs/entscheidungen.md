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
