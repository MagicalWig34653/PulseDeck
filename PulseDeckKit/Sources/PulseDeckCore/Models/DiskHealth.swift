/// A drive's own health report: the NVMe SMART / health information log page
/// (NVM Express base specification, log identifier 02h).
public struct DiskHealth: Hashable, Sendable {
    public enum Status: Hashable, Sendable {
        case good
        /// The drive raised a critical warning or its spare blocks are below the threshold.
        case warning
        /// The rated endurance is used up (`Percentage Used` ≥ 100).
        case wornOut
    }

    public var temperatureCelsius: Int
    public var status: Status
    /// Share of the rated write endurance used, in percent; may exceed 100.
    public var percentageUsed: Int
    public var availableSparePercent: Int
    /// Host reads and writes over the drive's life.
    public var bytesRead: UInt64
    public var bytesWritten: UInt64
    public var powerCycles: UInt64
    public var powerOnHours: UInt64
    public var unsafeShutdowns: UInt64
    public var mediaErrors: UInt64

    private static let logSize = 512
    private static let kelvinOffset = 273
    /// One "data unit" is 1000 blocks of 512 bytes.
    private static let dataUnitBytes: UInt64 = 512_000

    public init?(nvmeLog log: [UInt8]) {
        guard log.count >= Self.logSize else { return nil }
        // The counters are 128-bit little endian; 64 bits are plenty for any real drive.
        func integer(at offset: Int, bytes: Int = 8) -> UInt64 {
            (0..<bytes).reduce(0) { $0 | UInt64(log[offset + $1]) << (8 * $1) }
        }
        func dataBytes(at offset: Int) -> UInt64 {
            let (result, overflow) = integer(at: offset).multipliedReportingOverflow(by: Self.dataUnitBytes)
            return overflow ? .max : result
        }
        let kelvin = Int(integer(at: 1, bytes: 2))
        guard kelvin > 0 else { return nil }
        temperatureCelsius = kelvin - Self.kelvinOffset
        availableSparePercent = Int(log[3])
        percentageUsed = Int(log[5])
        status = log[0] != 0 || log[3] < log[4] ? .warning : percentageUsed >= 100 ? .wornOut : .good
        bytesRead = dataBytes(at: 32)
        bytesWritten = dataBytes(at: 48)
        powerCycles = integer(at: 112)
        powerOnHours = integer(at: 128)
        unsafeShutdowns = integer(at: 144)
        mediaErrors = integer(at: 160)
    }
}
