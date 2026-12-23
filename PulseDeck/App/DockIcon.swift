import AppKit
import PulseDeckCore

/// The only place that changes the activation policy.
@MainActor
enum DockIcon {
    static func apply(isMainWindowOpen: Bool) {
        let shows = DockPresence.showsDockIcon(
            hidesDockIcon: UserDefaults.standard.bool(forKey: PreferenceKey.hideDockIcon),
            isMainWindowOpen: isMainWindowOpen)
        NSApp.setActivationPolicy(shows ? .regular : .accessory)
    }
}
