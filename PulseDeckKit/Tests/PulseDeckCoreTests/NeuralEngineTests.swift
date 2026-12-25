import Foundation
import Testing
@testable import PulseDeckCore

@Suite("Neural Engine driver state")
struct NeuralEngineSnapshotTests {
    @Test func poweredDriverIsActive() {
        let snapshot = NeuralEngineSnapshot(powerManagement: ["CurrentPowerState": 1], deviceProperties: ["ANEDevicePropertyNumANECores": 16])
        #expect(snapshot == NeuralEngineSnapshot(isActive: true, coreCount: 16))
    }

    @Test func unpoweredDriverIsIdle() {
        let snapshot = NeuralEngineSnapshot(powerManagement: ["CurrentPowerState": 0], deviceProperties: nil)
        #expect(snapshot == NeuralEngineSnapshot(isActive: false, coreCount: nil))
    }

    @Test func missingPowerStateYieldsNoValueInsteadOfIdle() {
        #expect(NeuralEngineSnapshot(powerManagement: nil, deviceProperties: nil) == nil)
        #expect(NeuralEngineSnapshot(powerManagement: ["MaxPowerState": 1], deviceProperties: nil) == nil)
    }
}

@Suite("Neural Engine history and demand")
struct NeuralEngineHistoryTests {
    private func snapshot(_ second: UInt64, _ state: MetricState<NeuralEngineSnapshot>) -> SystemSnapshot {
        SystemSnapshot(
            sequence: second,
            timestamp: SampleTimestamp(monotonic: MonotonicInstant(nanoseconds: second * 1_000_000_000), wallClock: Date(timeIntervalSince1970: Double(second))),
            samplingMode: .foreground, cpu: .notSampled, memory: .notSampled, disks: .notSampled, network: .notSampled,
            gpu: .notSampled, energy: .notSampled, processes: .notSampled, neuralEngine: state
        )
    }

    private func active(_ isActive: Bool) -> MetricState<NeuralEngineSnapshot> {
        .available(NeuralEngineSnapshot(isActive: isActive, coreCount: 16))
    }

    @Test func historyStoresActiveAsOneAndGapsAsNil() {
        var history = SystemHistory()
        history.append(snapshot(1, active(false)))
        history.append(snapshot(2, active(true)))
        history.append(snapshot(3, .unavailable(.unsupportedHardware)))
        history.append(snapshot(4, .notSampled))
        #expect(history.neuralEngine.samples.map(\.values) == [[0], [1], [nil]])
    }

    @Test func activeShareCoversTheVisibleWindowOnly() {
        var history = SystemHistory()
        #expect(history.neuralEngineActiveShare == nil)
        // Older than one window before the newest sample: ignored.
        history.append(snapshot(1, active(true)))
        history.append(snapshot(100, active(false)))
        history.append(snapshot(101, active(true)))
        history.append(snapshot(102, .unavailable(.unsupportedHardware)))
        history.append(snapshot(103, active(false)))
        history.append(snapshot(104, active(false)))
        #expect(history.neuralEngineActiveShare == 0.25)
    }

    @Test func onlyThePerformanceSectionDemandsTheNeuralEngine() {
        let performance = ObservationState(isMainWindowVisible: true, visibleSection: .performance)
        #expect(SamplingDemand.policy(for: performance).demand.contains(.neuralEngine))
        #expect(!SamplingDemand.policy(for: ObservationState()).demand.contains(.neuralEngine))
        // The menu bar panel has no Neural Engine row.
        #expect(!SamplingDemand.policy(for: ObservationState(isMenuBarPanelVisible: true)).demand.contains(.neuralEngine))
    }
}
