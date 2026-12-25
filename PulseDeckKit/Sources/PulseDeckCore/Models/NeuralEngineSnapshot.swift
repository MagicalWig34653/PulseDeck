/// State of the Apple Neural Engine as published by its driver in the IORegistry.
///
/// macOS reports no compute utilization for the Neural Engine, only whether the driver keeps it
/// powered. It stays powered for a few seconds (1–6 s measured) after the last work (L‑17).
public struct NeuralEngineSnapshot: Hashable, Sendable {
    public var isActive: Bool
    public var coreCount: Int?

    public init(isActive: Bool, coreCount: Int?) {
        self.isActive = isActive
        self.coreCount = coreCount
    }

    /// Reads the `IOPowerManagement` and `DeviceProperties` dictionaries of the driver. `nil` when
    /// there is no power state, so a missing value is never shown as "idle".
    public init?(powerManagement: [String: Any]?, deviceProperties: [String: Any]?) {
        guard let powerState = powerManagement?["CurrentPowerState"] as? Int else { return nil }
        self.init(isActive: powerState > 0, coreCount: deviceProperties?["ANEDevicePropertyNumANECores"] as? Int)
    }
}
