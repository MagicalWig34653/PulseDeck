import Testing
@testable import PulseDeckCore

@Suite struct DockPresenceTests {
    /// Every combination of the setting and the main window; the same rule covers launching with
    /// and without the window.
    @Test(arguments: [
        (hidden: false, windowOpen: true, expected: true),
        (hidden: false, windowOpen: false, expected: false),
        (hidden: true, windowOpen: true, expected: false),
        (hidden: true, windowOpen: false, expected: false),
    ])
    func dockIcon(hidden: Bool, windowOpen: Bool, expected: Bool) {
        #expect(DockPresence.showsDockIcon(hidesDockIcon: hidden, isMainWindowOpen: windowOpen) == expected)
    }
}
