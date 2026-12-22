/// When PulseDeck shows a Dock icon: only while the main window is open, and never if the user
/// hid it. The menu bar item stays either way.
public enum DockPresence {
    public static func showsDockIcon(hidesDockIcon: Bool, isMainWindowOpen: Bool) -> Bool {
        isMainWindowOpen && !hidesDockIcon
    }
}
