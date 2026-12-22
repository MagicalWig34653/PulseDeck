# Decisions (short ADRs)

## 2026-12-21 · Neural Engine shown as active/idle from the public IORegistry
- **Decision:** `NeuralEngineMonitor` reads `H11ANEIn` `IOPowerManagement.CurrentPowerState` via public IOKit calls. No root, no private library, sandbox-safe, so both editions get it.
- **Why:** it is the only no-root, no-private-API signal that reacts to Core ML load (0 idle, 1 under load). It is not utilization, so the UI says so.
- **Watts:** only via private IOReport "Energy Model/ANE"; not built, asked the owner (L‑15).
- **UI language:** source strings are English (like the rest of the app); `PulseDeck/Localizable.xcstrings` adds German for the Neural Engine page only, so German systems show German there. Localizing the rest of the app is a separate decision.
- **Rejected:** a second source (IOReport bandwidth channels) for the same page, to avoid two competing values.
