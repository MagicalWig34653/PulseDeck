#if !APPSTORE
import Observation
import Sparkle

/// Self-update of the Direct edition with Sparkle: reads the signed appcast attached to the latest
/// GitHub release, downloads, installs and relaunches. The App Store edition is updated by the store
/// and does not link Sparkle (`scripts/verify-edition.sh` checks both).
@MainActor
@Observable
final class SoftwareUpdater: NSObject, SPUUpdaterDelegate {
    @ObservationIgnored private var controller: SPUStandardUpdaterController?

    /// Both are persisted by Sparkle in the user defaults; the defaults are in the Info.plist.
    var checksAutomatically = true {
        didSet { controller?.updater.automaticallyChecksForUpdates = checksAutomatically }
    }
    var installsAutomatically = true {
        didSet { controller?.updater.automaticallyDownloadsUpdates = installsAutomatically }
    }
    private(set) var lastCheck: Date?

    func start() {
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        checksAutomatically = controller.updater.automaticallyChecksForUpdates
        installsAutomatically = controller.updater.automaticallyDownloadsUpdates
        lastCheck = controller.updater.lastUpdateCheckDate
        self.controller = controller
        // Sparkle's own schedule waits up to a day; also look on every launch.
        if checksAutomatically {
            controller.updater.checkForUpdatesInBackground()
        }
    }

    func checkNow() {
        controller?.checkForUpdates(nil)
    }

    /// A downloaded update would otherwise wait until the app quits, which a menu bar monitor
    /// rarely does: install it right away and relaunch.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        immediateInstallHandler()
        return true
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        lastCheck = updater.lastUpdateCheckDate
    }
}
#endif
