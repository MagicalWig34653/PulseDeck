import Foundation
import Testing
@testable import PulseDeckCore

@Suite("NVMe health log")
struct DiskHealthTests {
    /// The values `smartctl -a` printed for the 970 EVO of the reference Mac.
    private var log: [UInt8] {
        var log = [UInt8](repeating: 0, count: 512)
        func put(_ value: UInt64, at offset: Int, bytes: Int = 8) {
            for index in 0..<bytes { log[offset + index] = UInt8(truncatingIfNeeded: value >> (8 * index)) }
        }
        put(316, at: 1, bytes: 2)  // Kelvin
        log[3] = 100
        log[4] = 10
        log[5] = 4
        put(366_732_513, at: 32)
        put(77_141_992, at: 48)
        put(3_933, at: 112)
        put(4_321, at: 128)
        put(595, at: 144)
        return log
    }

    @Test func parsesTheLogPage() throws {
        let health = try #require(DiskHealth(nvmeLog: log))
        #expect(health.temperatureCelsius == 43)
        #expect(health.status == .good)
        #expect(health.percentageUsed == 4)
        #expect(health.availableSparePercent == 100)
        #expect(health.bytesRead == 366_732_513 * 512_000)
        #expect(health.bytesWritten == 77_141_992 * 512_000)
        #expect(health.powerCycles == 3_933)
        #expect(health.powerOnHours == 4_321)
        #expect(health.unsafeShutdowns == 595)
        #expect(health.mediaErrors == 0)
    }

    @Test func warningsChangeTheStatus() throws {
        var warned = log
        warned[0] = 0x04  // reliability degraded
        #expect(try #require(DiskHealth(nvmeLog: warned)).status == .warning)
        var lowSpare = log
        lowSpare[3] = 5
        #expect(try #require(DiskHealth(nvmeLog: lowSpare)).status == .warning)
        var worn = log
        worn[5] = 100
        #expect(try #require(DiskHealth(nvmeLog: worn)).status == .wornOut)
    }

    @Test func rejectsShortAndEmptyLogs() {
        #expect(DiskHealth(nvmeLog: [UInt8](repeating: 0, count: 100)) == nil)
        // An all-zero page is no reading; 0 K must not show as −273 °C.
        #expect(DiskHealth(nvmeLog: [UInt8](repeating: 0, count: 512)) == nil)
    }
}

@Suite("Drive temperature limits and history")
struct DiskTemperatureTests {
    private var log: [UInt8] {
        var log = [UInt8](repeating: 0, count: 512)
        log[1] = 0x3C  // 316 K
        log[2] = 0x01
        return log
    }

    /// Identify Controller data with WCTEMP at byte 266 and CCTEMP at byte 268, both in Kelvin.
    private func identify(warning: UInt16, critical: UInt16) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: 4096)
        for (offset, value) in [(266, warning), (268, critical)] {
            data[offset] = UInt8(value & 0xFF)
            data[offset + 1] = UInt8(value >> 8)
        }
        return data
    }

    private func snapshot(disks: [DiskSnapshot]) -> SystemSnapshot {
        SystemSnapshot(
            sequence: 1,
            timestamp: SampleTimestamp(monotonic: MonotonicInstant(nanoseconds: 1_000_000_000), wallClock: Date(timeIntervalSince1970: 1)),
            samplingMode: .foreground,
            cpu: .notSampled, memory: .notSampled, disks: .available(disks), network: .unavailable(.notImplemented),
            gpu: .notSampled, energy: .notSampled, processes: .notSampled
        )
    }

    @Test func readsTheDrivesOwnLimits() throws {
        let health = try #require(DiskHealth(nvmeLog: log, identifyController: identify(warning: 358, critical: 360)))
        #expect(health.warningTemperatureCelsius == 85)
        #expect(health.criticalTemperatureCelsius == 87)
    }

    @Test func unreportedLimitsStayUnknown() throws {
        let zero = try #require(DiskHealth(nvmeLog: log, identifyController: identify(warning: 0, critical: 0)))
        #expect(zero.warningTemperatureCelsius == nil)
        #expect(zero.criticalTemperatureCelsius == nil)
        let missing = try #require(DiskHealth(nvmeLog: log))
        #expect(missing.warningTemperatureCelsius == nil)
        #expect(missing.criticalTemperatureCelsius == nil)
    }

    @Test func historyKeepsEachDrivesTemperature() throws {
        let health = try #require(DiskHealth(nvmeLog: log))
        var history = SystemHistory()
        let disk = DiskSnapshot(
            id: "disk0", name: "Test", connection: .internal, isRemovable: false,
            capacityBytes: .available(1), availableBytes: .available(1),
            readBytesPerSecond: .available(0), writeBytesPerSecond: .available(0),
            totalBytesRead: .available(0), totalBytesWritten: .available(0),
            activeTime: .unavailable(.noPublicAPI), health: .available(health))
        var silent = disk
        silent.id = "disk1"
        silent.health = .unavailable(.unsupportedHardware)
        history.append(snapshot(disks: [disk, silent]))
        #expect(history.diskTemperatures["disk0"]?.latest?.values == [43])
        // A drive without a reading gets no line, not a line at zero.
        #expect(history.diskTemperatures["disk1"] == nil)
    }
}
