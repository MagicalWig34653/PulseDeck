# Decisions (short ADRs)

## 2026-12-21 · Neural Engine shown as active/idle from the public IORegistry
- **Decision:** `NeuralEngineMonitor` reads `H11ANEIn` `IOPowerManagement.CurrentPowerState` via public IOKit calls. No root, no private library, sandbox-safe, so both editions get it.
- **Why:** it is the only no-root, no-private-API signal that reacts to Core ML load (0 idle, 1 under load). It is not utilization, so the UI says so.
- **Watts:** only via private IOReport "Energy Model/ANE"; not built, asked the owner (L‑15).
- **UI language:** the app UI is English only (no localization); the page follows it instead of mixing German in. German UI would be a separate, app-wide decision.
- **Rejected:** a second source (IOReport bandwidth channels) for the same page, to avoid two competing values.
