# Distribution

PulseDeck ships in two editions built from the same sources:

| | **Direct (GitHub)** | **Mac App Store / TestFlight** |
|---|---|---|
| Xcode target / scheme | `PulseDeck` | `PulseDeck-AppStore` |
| Bundle ID | `de.linolaske.PulseDeck` | `de.linolaske.PulseDeck.appstore` |
| App Sandbox | off (hardened runtime on) | **on** (`packaging/appstore/PulseDeck.entitlements`) |
| Compile flag | – | `APPSTORE` |
| Updates | Sparkle 2, signed appcast on GitHub Releases | by the App Store (no Sparkle) |
| Signing | Developer ID Application, notarized | Apple Distribution + Mac Installer Distribution |
| Feature set | everything | whatever the sandbox permits (see below) |
| Version | `MARKETING_VERSION` passed by the script | `MARKETING_VERSION` in the target (0.8.0), build number via script |

Team ID `J2DU2P47XW` (Lino Laske, paid program). Both scripts run **locally**. GitHub Actions never
produces official releases: `release.yml` is `workflow_dispatch` only and builds an *unsigned* CI DMG.

## Signing and credentials

- Certificates and provisioning profiles are created by Xcode (`-allowProvisioningUpdates`) with the
  account signed in to Xcode. The Developer ID and Distribution certificates are cloud-managed, so
  `security find-identity` does not list them and `codesign` cannot use them by name.
- The App Store Connect API key (`AuthKey_37QY6PR4A7`, role *Developer*) lives outside the repo
  (iCloud Drive → `Wichtiges/AppStoreConnect Keys/Notarisierung`). It is **only used for notarization**; it
  cannot register bundle IDs or cloud-sign. Never commit or print it.
- One-time notarytool profile (already done on the owner's Mac):
  ```sh
  xcrun notarytool store-credentials PulseDeck-Notary --key <AuthKey.p8> --key-id 37QY6PR4A7 --issuer <issuer-uuid>
  ```
- The bundle ID `de.linolaske.PulseDeck.appstore` was registered by exporting the archive once with
  `-allowProvisioningUpdates`; the App Store Connect app record was created by the owner.

## TestFlight / App Store

```sh
scripts/testflight.sh <build-number>   # archive PulseDeck-AppStore, export, upload to App Store Connect
```

The build number (`CURRENT_PROJECT_VERSION`) must be higher than every earlier upload for the same version.
Build 1 (0.8.0) was uploaded on 2026-10-24. `ITSAppUsesNonExemptEncryption=NO` is set, so no export-compliance
prompt appears. Remaining App Store Connect work (owner): screenshots, description, privacy policy URL,
privacy label ("Data Not Collected"), age rating, review notes (why process data is needed, local only).

### Sandbox limits (not yet audited in the running app)

The sandbox is expected to block or degrade: enumerating/inspecting other processes (`proc_listpids`,
`proc_pidinfo`), quitting/killing other processes, undocumented IOKit keys (GPU `PerformanceStatistics`,
disk statistics), SMC temperatures/fans, container/VM control sockets and tools, and network flow
statistics. The `APPSTORE` flag exists so such code can be compiled out or replaced by *Not Available*
states; **this gating has not been done yet** — check each page in a TestFlight build first.

## GitHub release (Direct)

```sh
scripts/release-direct.sh v0.9.0
```

Needs German release notes in `docs/release-notes/0.9.0.md` first (the update window shows them).
Archives the `PulseDeck` scheme, exports with Developer ID (`packaging/ExportOptions-DeveloperID.plist`),
checks the edition (`scripts/verify-edition.sh`), builds the DMG (`scripts/build-dmg.sh`), notarizes and
staples it, checks the app with `spctl`, writes the `.sha256`, signs the Sparkle appcast and attaches all
three to the GitHub release (creating it if needed, `--clobber` otherwise). The release is marked as
**latest** and not a pre-release, because installed apps read
`releases/latest/download/appcast.xml`. The DMG itself is not code-signed (the cloud-managed identity is
not usable by `codesign`); Gatekeeper accepts it through the stapled notarization ticket.
Tag pushes from cloud sessions are rejected, so the script (run on the Mac) creates releases via `gh`.

## Updates (Sparkle)

- The app (`PulseDeck/System/SoftwareUpdater.swift`, Settings → Updates) checks at launch and daily,
  downloads, installs and relaunches. Keys are in `packaging/Direct-Info.plist`; feed URL and public key
  are the build settings `SPARKLE_FEED_URL` / `SPARKLE_PUBLIC_KEY` of the `PulseDeck` target.
- The private EdDSA key exists **only in the login keychain** of the owner's Mac (account
  `de.linolaske.PulseDeck`), never in the repository. On the first release macOS asks whether
  `generate_appcast` may read it: choose **Always Allow**.
- Losing the key means installed copies accept no further update. Back it up once to a safe place
  outside the repo: `build/spm/artifacts/sparkle/Sparkle/bin/generate_keys --account de.linolaske.PulseDeck -x <file>`.
- v0.8.0 and older have no updater: users install the first Sparkle release by hand.
- Test without publishing: `scripts/e2e-update.sh` builds two versions, installs the older one and waits
  until it has updated itself (throwaway key, own bundle ID, localhost feed).
- **Never open a locally built app directly.** Use `scripts/verify-launch.sh <app> --open`: it checks
  the signatures first and does not launch a build that dyld would refuse (no crash dialog).
  `release-direct.sh` runs it with `--release` (same team, hardened runtime, library validation).
- Ad-hoc signed builds need `ENABLE_HARDENED_RUNTIME=NO` in Release (library validation otherwise refuses
  to load Sparkle); the CI workflows pass it.
