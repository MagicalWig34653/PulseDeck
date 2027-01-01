// What the pages show instead of, or next to, their content. The views switch on these values
// only, so that every state can be tested for appearing and disappearing again.
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

/// A whole page or section.
public enum PagePhase: Equatable, Sendable {
    case loading
    case unavailable(UnavailableReason)
    /// Nothing to list, for example because no supported software is installed.
    case empty
    case content

    /// Pages that draw their layout at once and fill in values (GPU, Neural Engine, Energy).
    public static func live<Value>(_ state: MetricState<Value>?) -> PagePhase {
        if let reason = state?.unavailableReason, !reason.isTransient { return .unavailable(reason) }
        return .content
    }

    /// Processes and containers: a spinner until the first answer.
    public static func list<Value>(_ state: MetricState<Value>?, emptyWhenNotApplicable: Bool = false) -> PagePhase {
        switch state {
        case .unavailable(.notApplicable)? where emptyWhenNotApplicable: .empty
        case .unavailable(let reason)? where !reason.isTransient: .unavailable(reason)
        case .available?, .unavailable?: .content
        case .notSampled?, nil: .loading
        }
    }

    public static func machines(_ state: MetricState<VirtualMachinesSnapshot>?) -> PagePhase {
        switch state {
        case .unavailable(.notApplicable)?: .empty
        case .unavailable(.awaitingBaseline)?, .notSampled?, nil: .loading
        case .unavailable(let reason)?: .unavailable(reason)
        case .available(let snapshot)?: snapshot.machines.isEmpty ? .empty : .content
        }
    }

    /// USB keeps showing the last tree while a new one is on its way.
    public static func usb<Value>(_ state: MetricState<Value>?, hasSnapshot: Bool) -> PagePhase {
        if let reason = state?.unavailableReason, !reason.isTransient { return .unavailable(reason) }
        return hasSnapshot ? .content : .loading
    }

    /// Traffic keeps showing recorded totals, whatever the latest reading says.
    public static func traffic<Value>(_ state: MetricState<Value>?, ledgerIsEmpty: Bool, hasBuilt: Bool) -> PagePhase {
        if let reason = state?.unavailableReason, !reason.isTransient, ledgerIsEmpty { return .unavailable(reason) }
        let isWaiting = switch state {
        case nil, .notSampled?: true
        case .unavailable(let reason)?: reason.isTransient
        case .available?: false
        }
        return !hasBuilt || (ledgerIsEmpty && isWaiting) ? .loading : .content
    }
}

/// A single value: a dash, the value, or "Not Available" with the reason written below.
public enum ValueNotice: Equatable, Sendable {
    case pending
    case value
    case notAvailable(UnavailableReason)

    public static func resolve<Value>(_ state: MetricState<Value>?) -> ValueNotice {
        switch state {
        case .available?: .value
        case .unavailable(let reason)? where !reason.isTransient: .notAvailable(reason)
        case .unavailable?, .notSampled?, nil: .pending
        }
    }
}

/// What is known about the battery.
public enum BatteryPresence: Equatable, Sendable {
    case unknown
    case absent
    case present

    public static func resolve(_ energy: MetricState<EnergySnapshot>?) -> BatteryPresence {
        switch energy?.value?.battery {
        case .available?: .present
        case .unavailable(.unsupportedHardware)?: .absent
        default: .unknown
        }
    }
}

/// The note in place of a drive's health readings.
public enum DiskHealthNotice: Equatable, Sendable {
    case hidden
    case readings
    case noData
    case notAllowed
    case noAnswer

    public static func resolve<Value>(_ state: MetricState<Value>?) -> DiskHealthNotice {
        switch state {
        case .available?: .readings
        case .unavailable(.unsupportedHardware)?: .noData
        case .unavailable(.permissionDenied)?: .notAllowed
        case .unavailable(.transientFailure)?: .noAnswer
        case .unavailable?, .notSampled?, nil: .hidden
        }
    }
}

/// Why neither source of the Traffic page answered.
public enum FlowAccess {
    /// `processListError` is the `errno` of the process list behind the socket table, the last
    /// source tried. A refusal (the App Store sandbox) is lasting, everything else may pass.
    public static func failureReason(processListError: Int32) -> UnavailableReason {
        processListError == EPERM || processListError == EACCES
            ? .permissionDenied
            : .transientFailure("neither network statistics nor the socket table could be read")
    }
}
