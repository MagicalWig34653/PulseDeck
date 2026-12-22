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

    /// Read from Sparkle on every access: it persists them, and reports automatic installation as off
    /// while automatic checks are off, so a stored copy would go stale.
    var checksAutomatically: Bool {
        get {
            access(keyPath: \.checksAutomatically)
            return controller?.updater.automaticallyChecksForUpdates ?? true
        }
        set {
            withMutation(keyPath: \.checksAutomatically) {
                controller?.updater.automaticallyChecksForUpdates = newValue
            }
        }
    }
    var installsAutomatically: Bool {
        get {
            access(keyPath: \.installsAutomatically)
            access(keyPath: \.checksAutomatically)
            return controller?.updater.automaticallyDownloadsUpdates ?? true
        }
        set {
            withMutation(keyPath: \.installsAutomatically) {
                controller?.updater.automaticallyDownloadsUpdates = newValue
            }
        }
    }
    private(set) var lastCheck: Date?

    func start() {
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        lastCheck = controller.updater.lastUpdateCheckDate
        self.controller = controller
        // Sparkle's own schedule waits up to a day; also look on every launch.
        if controller.updater.automaticallyChecksForUpdates {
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
