import PulseDeckCore
import SwiftUI

@main
enum PulseDeckMain {
    static func main() {
        // scripts/verify-launch.sh: reaching this line means dyld accepted every embedded library.
        if CommandLine.arguments.contains("--launch-check") { exit(0) }
        PulseDeckApp.main()
    }
}

struct PulseDeckApp: App {
    @NSApplicationDelegateAdaptor(AppLifecycleController.self) private var lifecycle
    @AppStorage(PreferenceKey.showMainWindowAtLaunch) private var showMainWindowAtLaunch = true

    @AppStorage(PreferenceKey.hideMenuBarItemForTests) private var hideMenuBarItemForTests = false

    var body: some Scene {
        Window("PulseDeck", id: SceneID.mainWindow) {
            MainWindowView()
                .environment(lifecycle.appState)
        }
        .commands { SectionCommands(appState: lifecycle.appState) }
        .defaultSize(width: 980, height: 640)
        .defaultLaunchBehavior(showMainWindowAtLaunch ? .presented : .suppressed)

        MenuBarExtra(isInserted: Binding(get: { !hideMenuBarItemForTests }, set: { _ in })) {
            MenuBarContentView()
                .environment(lifecycle.appState)
        } label: {
            MenuBarLabel()
                .environment(lifecycle.appState)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(lifecycle.appState)
#if !APPSTORE
                .environment(lifecycle.softwareUpdater)
#endif
        }
    }
}

/// View menu: every section with ⌘1 … ⌘6. Opens the main window when it is closed.
private struct SectionCommands: Commands {
    let appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            ForEach(Array(zip(AppSection.allCases, AppShortcut.sections)), id: \.0) { section, shortcut in
                Button {
                    appState.requestedSection = section
                    openWindow(id: SceneID.mainWindow)
                } label: {
                    Text(section.title)
                }
                .keyboardShortcut(shortcut.swiftUI)
            }
            Divider()
        }
    }
}
