#if os(macOS)
import Foundation
import IOKit
import PulseDeckCore

/// Whether the Apple Neural Engine is powered.
///
/// Public IOKit registry calls on the `H11ANEIn` driver (the class name is used by all Apple
/// silicon generations so far). The properties themselves are undocumented and labelled as such in
/// the UI (TECHNICAL_LIMITATIONS.md L‑17). No root, no private library, works in the App Sandbox.
public actor NeuralEngineMonitor: TelemetryProvider {
    private static let driverClass = "H11ANEIn"

    public init() {}

    static var hasDriver: Bool {
        withDriver { _ in true } ?? false
    }

    public func capability() -> TelemetryCapability {
        Self.hasDriver ? .supported : .unsupported(.unsupportedHardware)
    }

    public func sample(at instant: MonotonicInstant) -> MetricState<NeuralEngineSnapshot> {
        Self.withDriver { driver -> MetricState<NeuralEngineSnapshot> in
            func dictionary(_ key: String) -> [String: Any]? {
                IORegistryEntryCreateCFProperty(driver, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any]
            }
            guard let snapshot = NeuralEngineSnapshot(powerManagement: dictionary("IOPowerManagement"), deviceProperties: dictionary("DeviceProperties")) else {
                return .unavailable(.noPublicAPI)
            }
            return .available(snapshot)
        } ?? .unavailable(.unsupportedHardware)
    }

    public func invalidateBaselines() {}

    /// Runs `body` with the driver's registry entry, or returns `nil` when there is none (Intel, VMs).
    private static func withDriver<Value>(_ body: (io_service_t) -> Value) -> Value? {
        let driver = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(driverClass))
        guard driver != 0 else { return nil }
        defer { IOObjectRelease(driver) }
        return body(driver)
    }
}
#endif
