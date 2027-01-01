import PulseDeckCore
import SwiftUI

/// Disk page (SPEC §15) for one storage device chosen in the Performance list, where every
/// disk has its own entry: throughput, capacity and cumulative transfer. Active time has no public
/// API (TECHNICAL_LIMITATIONS.md L‑3).
struct DiskPerformanceView: View {
    @Environment(AppState.self) private var appState
    /// The disk to show (BSD name); `nil` shows the first disk.
    let diskID: String?

    private var state: MetricState<[DiskSnapshot]>? { appState.latestSnapshot?.disks }

    private var selectedDisk: DiskSnapshot? {
        guard let disks = state?.value else { return nil }
        guard let diskID else { return disks.first }
        return disks.first { $0.id == diskID }
    }

    var body: some View {
        if let reason = state?.unavailableReason, !reason.isTransient {
            CategoryUnavailableView(category: .disks, reason: reason)
        } else if let diskID, state?.value != nil, selectedDisk == nil {
            // The disk was ejected or unplugged while its page was open.
            ContentUnavailableView {
                Label(diskID, systemImage: ResourceCategory.disks.systemImage)
            } description: {
                Group {
                    Text("This disk is no longer connected.")
                }
                .foregroundStyle(.readableSecondary)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let selected = selectedDisk
                    DetailHeader(
                        title: selected?.name ?? String(localized: "Disks"),
                        subtitle: selected.map(Self.subtitle),
                        value: selected.map(Self.throughput)
                    )

                    TimeSeriesChart(
                        history: selected.flatMap { appState.history.disks[$0.id] } ?? MetricHistory(seriesCount: 2),
                        series: [
                            ChartSeries(label: "Read", color: .teal, value: { $0.values[0] }),
                            ChartSeries(label: "Write", color: .orange, value: { $0.values[1] }),
                        ],
                        yAxis: .automatic(minimum: Self.minimumChartScale),
                        format: Format.rate,
                        accessibilityLabel: Text("Disk throughput of \(selected?.name ?? "")")
                    )
                    .frame(height: 200)

                    if let selected {
                        DetailSection(title: "Throughput") {
                            StatisticView(label: "Read", value: selected.readBytesPerSecond.map(Format.rate))
                            StatisticView(label: "Write", value: selected.writeBytesPerSecond.map(Format.rate))
                            StatisticView(label: "Total Read", value: selected.totalBytesRead.map(Format.storage),
                                          help: "Bytes read since the device was attached.")
                            StatisticView(label: "Total Written", value: selected.totalBytesWritten.map(Format.storage),
                                          help: "Bytes written since the device was attached.")
                            StatisticView(label: "Active Time", value: selected.activeTime.map(Format.percent),
                                          help: "macOS exposes no busy-time counter for storage devices.")
                        }
                        DiskHealthSection(health: selected.health, temperatures: appState.history.diskTemperatures[selected.id],
                                          driveName: selected.name)
                        DetailSection(title: "Capacity") {
                            StatisticView(label: "Capacity", value: selected.capacityBytes.map(Format.storage))
                            StatisticView(label: "Available", value: selected.availableBytes.map(Format.storage),
                                          help: "Free space on the device's mounted volumes, as Finder reports it (includes purgeable space).")
                            StatisticView(label: "Used", value: Self.used(selected),
                                          help: "Capacity minus available space; includes partitions that are not mounted.")
                            StatisticView(label: "Removable", value: .available(selected.isRemovable ? String(localized: "Yes") : String(localized: "No")))
                        }
                        DetailSection(title: "Device") {
                            StatisticView(label: "Bus", value: selected.bus.map { .available($0) } ?? .unavailable(.unsupportedHardware),
                                          help: "Physical interconnect reported by the storage driver.")
                            StatisticView(label: "Mount Point", value: Self.mountPoint(selected),
                                          help: Self.mountPointsHelp(selected))
                            StatisticView(label: "Snapshots", value: selected.snapshotCount.map { String($0) },
                                          help: "APFS snapshots (for example Time Machine local snapshots) on the disk's mounted volumes.")
                            StatisticView(label: "Snapshot Space", value: selected.snapshotBytes.map(Format.storage),
                                          help: "macOS provides no public API for the space held only by snapshots.")
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    /// 100 kB/s: keeps idle-time metadata writes from filling the chart.
    private static let minimumChartScale = 100_000.0

    private static func subtitle(_ disk: DiskSnapshot) -> String {
        [disk.connection.label, disk.id, disk.capacityBytes.value.map(Format.storage)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private static func throughput(_ disk: DiskSnapshot) -> MetricState<String> {
        disk.readBytesPerSecond.flatMap { read in
            disk.writeBytesPerSecond.map { written in "R \(Format.rate(read))  W \(Format.rate(written))" }
        }
    }

    /// The first mount point ("/" first), with the count of the others.
    private static func mountPoint(_ disk: DiskSnapshot) -> MetricState<String> {
        guard let first = disk.mountPoints.first else { return .unavailable(.notApplicable) }
        let others = disk.mountPoints.count - 1
        return .available(others > 0 ? String(localized: "\(first) + \(others) more") : first)
    }

    private static func mountPointsHelp(_ disk: DiskSnapshot) -> LocalizedStringResource {
        disk.mountPoints.count > 1 ? "\(disk.mountPoints.joined(separator: "\n"))" : "Where the disk's volume is mounted."
    }

    private static func used(_ disk: DiskSnapshot) -> MetricState<String> {
        disk.capacityBytes.flatMap { capacity in
            disk.availableBytes.map { available in Format.storage(capacity > available ? capacity - available : 0) }
        }
    }
}

/// Temperature and SMART report of one drive, or in plain words why there is none. Disk images
/// have no drive behind them, so they get no section.
private struct DiskHealthSection: View {
    let health: MetricState<DiskHealth>
    let temperatures: MetricHistory?
    let driveName: String

    /// Scale of the temperature chart when the drive names no warning limit.
    private static let fallbackChartScale = 100.0

    var body: some View {
        switch DiskHealthNotice.resolve(health) {
        case .readings:
            if let health = health?.value {
                if let temperatures {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Temperature")
                            .font(.headline)
                        TimeSeriesChart(
                            history: temperatures,
                            series: [ChartSeries(label: "Temperature", color: .red, value: { $0.values[0] })],
                            yAxis: .automatic(minimum: health.warningTemperatureCelsius.map(Double.init) ?? Self.fallbackChartScale),
                            format: Format.temperature,
                            accessibilityLabel: Text("Temperature of \(driveName)")
                        )
                        .frame(height: 120)
                    }
                }
                DetailSection(title: "Health") {
                    StatisticView(label: "Temperature", value: .available(Format.temperature(Double(health.temperatureCelsius))),
                                  help: "The drive's own sensor, read every 10 seconds.")
                    StatisticView(label: "Warning Temperature", value: Self.limit(health.warningTemperatureCelsius),
                                  help: "Above this the drive considers itself too hot.")
                    StatisticView(label: "Critical Temperature", value: Self.limit(health.criticalTemperatureCelsius),
                                  help: "Above this the drive may slow down or switch off to protect itself.")
                    StatisticView(label: "Condition", value: .available(Self.condition(health.status)),
                                  help: "From the drive's own warnings, spare blocks and wear.")
                    StatisticView(label: "Wear", value: .available(Format.percent(Double(health.percentageUsed) / 100)),
                                  help: "Share of the rated write endurance used. A drive keeps working past 100 %, but is no longer covered by its rating.")
                    StatisticView(label: "Spare Blocks", value: .available(Format.percent(Double(health.availableSparePercent) / 100)),
                                  help: "Reserve blocks left to replace failing ones.")
                    StatisticView(label: "Lifetime Written", value: .available(Format.storage(health.bytesWritten)),
                                  help: "Over the drive's whole life.")
                    StatisticView(label: "Lifetime Read", value: .available(Format.storage(health.bytesRead)),
                                  help: "Over the drive's whole life.")
                    StatisticView(label: "Power-On Time", value: .available(String(localized: "\(health.powerOnHours.formatted()) hours")))
                    StatisticView(label: "Power Cycles", value: .available(health.powerCycles.formatted()))
                    StatisticView(label: "Unsafe Shutdowns", value: .available(health.unsafeShutdowns.formatted()),
                                  help: "Times the drive lost power without being shut down first.")
                    StatisticView(label: "Media Errors", value: .available(health.mediaErrors.formatted()),
                                  help: "Data the drive could not recover.")
                }
            }
        case .noData:
            note("This drive, or the way it is connected, passes no temperature or health data to macOS. USB enclosures and network drives usually do not; NVMe drives built in or in a Thunderbolt / USB4 enclosure do.")
        case .notAllowed:
            #if APPSTORE
            note("The App Store edition of PulseDeck is not allowed to read temperature and health data. The direct download from GitHub can.")
            #else
            note("macOS did not allow PulseDeck to read this drive's temperature and health data.")
            #endif
        case .noAnswer:
            note("The drive did not answer the health request. PulseDeck tries again in a few seconds.")
        case .hidden:
            EmptyView()
        }
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        GroupBox {
            SourceNote(text: text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
        } label: {
            Text("Health")
                .font(.headline)
        }
    }

    private static func limit(_ celsius: Int?) -> MetricState<String> {
        celsius.map { .available(Format.temperature(Double($0))) } ?? .unavailable(.unsupportedHardware)
    }

    private static func condition(_ status: DiskHealth.Status) -> String {
        switch status {
        case .good: String(localized: "Good")
        case .warning: String(localized: "Warning")
        case .wornOut: String(localized: "Worn out")
        }
    }
}
