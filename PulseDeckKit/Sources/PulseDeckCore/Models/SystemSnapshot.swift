import Foundation

/// When a sample was taken: monotonic time for math, wall-clock time for display (SPEC §6).
public struct SampleTimestamp: Hashable, Sendable {
    public var monotonic: MonotonicInstant
    public var wallClock: Date

    public init(monotonic: MonotonicInstant, wallClock: Date) {
        self.monotonic = monotonic
        self.wallClock = wallClock
    }
}

/// One immutable batch of telemetry delivered to the UI per tick (SPEC §5).
public struct SystemSnapshot: Sendable {
    /// Strictly increasing per engine instance.
    public var sequence: UInt64
    public var timestamp: SampleTimestamp
    public var samplingMode: SamplingPolicy.Mode
    public var cpu: MetricState<CPUSnapshot>
    public var memory: MetricState<MemorySnapshot>
    public var disks: MetricState<[DiskSnapshot]>
    public var network: MetricState<NetworkSnapshot>
    public var gpu: MetricState<GPUSnapshot>
    public var neuralEngine: MetricState<NeuralEngineSnapshot>
    public var energy: MetricState<EnergySnapshot>
    public var processes: MetricState<[ProcessSnapshot]>
    public var cpuFrequency: MetricState<CPUFrequencySnapshot>
    public var tailscale: MetricState<TailscaleSnapshot>
    public var containers: MetricState<ContainersSnapshot>
    public var usb: MetricState<USBSnapshot>
    public var thermals: MetricState<ThermalSnapshot>
    public var virtualMachines: MetricState<VirtualMachinesSnapshot>
    public var flows: MetricState<NetworkFlowsSnapshot>

    public init(sequence: UInt64, timestamp: SampleTimestamp, samplingMode: SamplingPolicy.Mode, cpu: MetricState<CPUSnapshot>, memory: MetricState<MemorySnapshot>, disks: MetricState<[DiskSnapshot]>, network: MetricState<NetworkSnapshot>, gpu: MetricState<GPUSnapshot>, energy: MetricState<EnergySnapshot>, processes: MetricState<[ProcessSnapshot]>, cpuFrequency: MetricState<CPUFrequencySnapshot> = .notSampled, tailscale: MetricState<TailscaleSnapshot> = .notSampled, containers: MetricState<ContainersSnapshot> = .notSampled, usb: MetricState<USBSnapshot> = .notSampled, thermals: MetricState<ThermalSnapshot> = .notSampled, virtualMachines: MetricState<VirtualMachinesSnapshot> = .notSampled, flows: MetricState<NetworkFlowsSnapshot> = .notSampled, neuralEngine: MetricState<NeuralEngineSnapshot> = .notSampled) {
        self.sequence = sequence
        self.timestamp = timestamp
        self.samplingMode = samplingMode
        self.cpu = cpu
        self.memory = memory
        self.disks = disks
        self.network = network
        self.gpu = gpu
        self.neuralEngine = neuralEngine
        self.energy = energy
        self.processes = processes
        self.cpuFrequency = cpuFrequency
        self.tailscale = tailscale
        self.containers = containers
        self.usb = usb
        self.thermals = thermals
        self.virtualMachines = virtualMachines
        self.flows = flows
    }
}
