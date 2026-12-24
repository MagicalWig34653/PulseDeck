import PulseDeckCore
import SwiftUI

/// Preferences (SPEC §32): General (launch at login, window behaviour), Navigation, Sidebar
/// (which disks and interfaces the Performance list shows), Menu Bar and, in the Direct edition,
/// Updates.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") {
                GeneralSettings()
            }
            Tab("Navigation", systemImage: "sidebar.left") {
                NavigationSettings()
            }
            Tab("Sidebar", systemImage: "list.bullet") {
                SidebarSettings()
            }
            Tab("Menu Bar", systemImage: "menubar.rectangle") {
                MenuBarSettings()
            }
#if !APPSTORE
            Tab("Updates", systemImage: "arrow.down.circle") {
                UpdateSettings()
            }
#endif
        }
        .frame(width: 440)
    }
}

private struct GeneralSettings: View {
    @Environment(AppState.self) private var appState
    @AppStorage(PreferenceKey.smoothChartScrolling) private var smoothChartScrolling = true
    @AppStorage(PreferenceKey.chartGridStyle) private var chartGridStyle: ChartGridStyle = .scrolling
    @AppStorage(PreferenceKey.resolveTrafficHostNames) private var resolveTrafficHostNames = true
    @AppStorage(PreferenceKey.showMainWindowAtLaunch) private var showMainWindowAtLaunch = true
    @AppStorage(PreferenceKey.keepRunningWhenWindowCloses) private var keepRunningWhenWindowCloses = true
    @AppStorage(PreferenceKey.hideDockIcon) private var hideDockIcon = false
    @State private var loginItem = LoginItemController()

    var body: some View {
        @Bindable var appState = appState
        Form {
            Section {
                Picker("Refresh while visible", selection: $appState.foregroundRefreshInterval) {
                    ForEach(ForegroundRefreshInterval.allCases) { interval in
                        Text(interval.title).tag(interval)
                    }
                }
                Toggle("Smooth chart scrolling", isOn: $smoothChartScrolling)
                Picker("Chart grid", selection: $chartGridStyle) {
                    ForEach(ChartGridStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
            } header: {
                Text("Refresh")
            } footer: {
                Text("Charts scroll smoothly only while the window is in front, and never with Reduce Motion. Hold Control to pause updates in the window.")
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .foregroundStyle(.readableSecondary)
            }
            Section {
                Toggle("Record traffic while the window is closed", isOn: $appState.recordsTrafficInBackground)
                Toggle("Look up host names of destinations", isOn: $resolveTrafficHostNames)
            } header: {
                Text("Traffic")
            } footer: {
                Text("Totals per destination only count what PulseDeck saw while it was recording. Host names are looked up with your Mac's DNS resolver (reverse lookups of the destination addresses).")
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .foregroundStyle(.readableSecondary)
            }
            Section {
                Toggle("Launch at login", isOn: Binding(get: { loginItem.isEnabled }, set: { loginItem.setEnabled($0) }))
                if loginItem.requiresApproval {
                    HStack {
                        Label("Allow PulseDeck in System Settings to finish turning this on.", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.readableSecondary)
                        Spacer()
                        Button("Open Login Items…") { loginItem.openSystemSettings() }
                    }
                    .font(.callout)
                }
                if let error = loginItem.lastError {
                    Label {
                        Text("Launch at login could not be changed: \(error)")
                    } icon: {
                        Image(systemName: "xmark.octagon")
                    }
                    .font(.callout)
                    .foregroundStyle(.red)
                }
            }
            Section {
                Toggle("Show main window at launch", isOn: $showMainWindowAtLaunch)
                Toggle("Keep running when window closes", isOn: $keepRunningWhenWindowCloses)
                Toggle("Hide Dock icon", isOn: $hideDockIcon)
            } footer: {
                Text("When the window is closed, PulseDeck stays in the menu bar. Without the Dock icon it also does not appear in Cmd-Tab and has no menus of its own at the top of the screen; open it from the menu bar.")
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .foregroundStyle(.readableSecondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            loginItem.refresh()
            NSApp.activate()
        }
        .onChange(of: hideDockIcon) {
            let settingsWindow = NSApp.keyWindow
            DockIcon.apply(isMainWindowOpen: appState.mainWindowVisibility != .closed)
            // Changing the activation policy sends the app to the back; keep Settings in front.
            DispatchQueue.main.async {
                NSApp.activate()
                settingsWindow?.makeKeyAndOrderFront(nil)
            }
        }
    }
}

private struct NavigationSettings: View {
    @AppStorage(PreferenceKey.navigationPresentation) private var presentation: NavigationPresentation = .topBar

    var body: some View {
        Form {
            Picker("Navigation style", selection: $presentation) {
                ForEach(NavigationPresentation.allCases) { presentation in
                    Text(presentation.title).tag(presentation)
                }
            }
            .pickerStyle(.radioGroup)
        }
        .formStyle(.grouped)
    }
}

#if !APPSTORE
private struct UpdateSettings: View {
    @Environment(SoftwareUpdater.self) private var updater

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var body: some View {
        @Bindable var updater = updater
        Form {
            Section {
                Toggle("Check for updates automatically", isOn: $updater.checksAutomatically)
                Toggle("Download and install updates automatically", isOn: $updater.installsAutomatically)
                    .disabled(!updater.checksAutomatically)
            } footer: {
                Text("PulseDeck checks at launch and once a day. With automatic installation it restarts by itself as soon as a new version is ready.")
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .foregroundStyle(.readableSecondary)
            }
            Section {
                LabeledContent("Installed version", value: version)
                LabeledContent("Last checked") {
                    if let lastCheck = updater.lastCheck {
                        Text(lastCheck, format: .dateTime.day().month().year().hour().minute())
                    } else {
                        Text("Never")
                    }
                }
                LabeledContent("Look for a new version") {
                    Button("Check Now") { updater.checkNow() }
                }
            }
        }
        .formStyle(.grouped)
    }
}
#endif

private struct MenuBarSettings: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        Form {
            Section {
                Picker("Menu bar metric", selection: $appState.menuBarMetric) {
                    ForEach(MenuBarMetric.allCases) { metric in
                        Text(metric.title).tag(metric)
                    }
                }
            } footer: {
                Text("Battery Power is the battery's charge (+) or discharge (−) power, derived from voltage × current — not the Mac's total power use. Battery metrics need a Mac with a battery.")
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .foregroundStyle(.readableSecondary)
            }
            Section {
                Picker("Refresh in background", selection: $appState.backgroundRefreshInterval) {
                    ForEach(BackgroundRefreshInterval.allCases) { interval in
                        Text(interval.title).tag(interval)
                    }
                }
            } footer: {
                Text("While the main window and the menu bar panel are closed, metrics refresh less often to save energy. GPU, energy and process data are then collected only if the menu bar metric needs them.")
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .foregroundStyle(.readableSecondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// Which disks and network interfaces the Performance list shows. Lists every device currently
/// present, including those hidden by default (disk images, loopback, never-used interfaces).
private struct SidebarSettings: View {
    @Environment(AppState.self) private var appState

    private var disks: [DiskSnapshot] { appState.latestSnapshot?.disks.value ?? [] }

    private var interfaces: [NetworkInterfaceSnapshot] {
        (appState.latestSnapshot?.network.value?.interfaces ?? [])
            .sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    var body: some View {
        Form {
            Section {
                if disks.isEmpty {
                    Text("No disks found.").foregroundStyle(.readableSecondary)
                }
                ForEach(disks) { disk in
                    DeviceVisibilityToggle(
                        title: disk.name,
                        detail: [disk.id, disk.connection.label].joined(separator: " · "),
                        systemImage: disk.connection.systemImage,
                        key: SidebarVisibility.key(disk: disk.id),
                        hiddenByDefault: SidebarVisibility.isHiddenByDefault(disk),
                        defaultReason: "Disk images are hidden by default."
                    )
                }
            } header: {
                Text("Disks")
            }
            Section {
                ForEach(interfaces) { interface in
                    DeviceVisibilityToggle(
                        title: interface.title,
                        detail: [interface.id, interface.kind.label].joined(separator: " · "),
                        systemImage: interface.kind.systemImage,
                        key: SidebarVisibility.key(networkInterface: interface.id),
                        hiddenByDefault: SidebarVisibility.isHiddenByDefault(interface),
                        defaultReason: "Loopback and interfaces that have never carried traffic are hidden by default."
                    )
                }
            } header: {
                Text("Network Interfaces")
            } footer: {
                HStack {
                    Text("Hidden devices are still monitored. You can also hide a device from its context menu in the Performance list.")
                        .font(.caption)
                        .foregroundStyle(.readableSecondary)
                        .foregroundStyle(.readableSecondary)
                    Spacer()
                    Button("Restore Defaults") {
                        appState.sidebarVisibility = SidebarVisibility()
                    }
                    .disabled(!appState.sidebarVisibility.hasOverrides)
                }
            }
        }
        .formStyle(.grouped)
        .frame(minHeight: 360)
    }
}

private struct DeviceVisibilityToggle: View {
    @Environment(AppState.self) private var appState
    let title: String
    let detail: String
    let systemImage: String
    let key: String
    let hiddenByDefault: Bool
    let defaultReason: LocalizedStringResource

    var body: some View {
        Toggle(isOn: Binding(
            get: { appState.sidebarVisibility.isVisible(key, hiddenByDefault: hiddenByDefault) },
            set: { appState.sidebarVisibility.setVisible($0, key, hiddenByDefault: hiddenByDefault) }
        )) {
            Label {
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: title)
                    Text(verbatim: detail)
                        .font(.caption)
                        .foregroundStyle(.readableSecondary)
                        .foregroundStyle(.readableSecondary)
                }
            } icon: {
                Image(systemName: systemImage)
            }
        }
        .help(hiddenByDefault ? Text(defaultReason) : Text(verbatim: ""))
    }
}
