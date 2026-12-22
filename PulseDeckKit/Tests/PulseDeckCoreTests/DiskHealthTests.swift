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
