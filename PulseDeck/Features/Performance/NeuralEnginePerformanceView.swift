import PulseDeckCore
import SwiftUI

/// Neural Engine page: whether the Neural Engine is powered, and for which share of the last
/// minute. macOS has no public utilization or power figure for it (TECHNICAL_LIMITATIONS.md L‑17).
struct NeuralEnginePerformanceView: View {
    @Environment(AppState.self) private var appState

    private var state: MetricState<NeuralEngineSnapshot>? { appState.latestSnapshot?.neuralEngine }

    var body: some View {
        if let reason = state?.unavailableReason, !reason.isTransient {
            ContentUnavailableView {
                Label("Neural Engine", systemImage: ResourceCategory.neuralEngine.systemImage)
            } description: {
                Group {
                    Text("Not Available")
                    Text("PulseDeck found no Neural Engine it can read on this Mac. Intel Macs and virtual machines have none.")
                }
                .foregroundStyle(.readableSecondary)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let cores = state?.value?.coreCount
                    DetailHeader(
                        title: String(localized: "Neural Engine"),
                        subtitle: cores.map { String(localized: "\($0) cores") },
                        value: state?.map(\.activityLabel)
                    )

                    TimeSeriesChart(
                        history: appState.history.neuralEngine,
                        series: [ChartSeries(label: "Active", color: .pink, value: { $0.values[0] })],
                        yAxis: .fraction,
                        format: Format.percent,
                        accessibilityLabel: Text("Neural Engine activity")
                    )
                    .frame(height: 200)
                    SourceNote(text: "The chart shows when the Neural Engine was switched on (100%) or off (0%), not how hard it worked: macOS reports no load or power figure for it. It stays on for a few seconds after its last task. Read from an undocumented macOS driver value.")

                    DetailSection(title: "Activity") {
                        StatisticView(label: "Now", value: state?.map(\.activityLabel) ?? .notSampled)
                        StatisticView(label: "Active, Last 60 s",
                                      value: appState.history.neuralEngineActiveShare.map { .available(Format.percent($0)) } ?? .notSampled,
                                      help: "Share of the last minute's measurements in which the Neural Engine was switched on.")
                        StatisticView(label: "Cores", value: cores.map { .available("\($0)") } ?? .notSampled)
                    }
                }
                .padding(20)
            }
        }
    }
}
