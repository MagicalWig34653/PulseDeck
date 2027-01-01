import Testing
@testable import PulseDeckCore

/// One test per state display: when it appears, when it goes away again, and that lasting ones
/// stay. The views switch on these values only.
@Suite("Display states")
struct DisplayStateTests {
    private typealias State = MetricState<Int>
    private let failure = State.unavailable(.transientFailure("x"))

    private func battery(_ state: MetricState<BatterySnapshot>) -> MetricState<EnergySnapshot> {
        .available(EnergySnapshot(battery: state, systemPowerWatts: .unavailable(.notApplicable),
            cpuPowerWatts: .unavailable(.noPublicAPI), gpuPowerWatts: .unavailable(.noPublicAPI),
            adapterRatingWatts: .unavailable(.notApplicable)))
    }
    private var someBattery: BatterySnapshot {
        BatterySnapshot(charge: 0.5, isCharging: false, powerSource: .ac, timeRemaining: .unavailable(.notApplicable),
            voltageVolts: .available(12), currentAmperes: .available(0), batteryPowerWatts: .unavailable(.unsupportedHardware))
    }

    @Test func diskHealthNoteAppearsAndIsReplacedByReadings() {
        let sequence: [State?] = [nil, .notSampled, failure, .available(1), .unavailable(.permissionDenied),
                                  .unavailable(.permissionDenied), .unavailable(.unsupportedHardware), nil]
        #expect(sequence.map(DiskHealthNotice.resolve) == [.hidden, .hidden, .noAnswer, .readings, .notAllowed,
                                                           .notAllowed, .noData, .hidden])
    }

    @Test func neuralEngineLoadingDashGivesWayToTheValue() {
        let sequence: [State?] = [nil, .notSampled, failure, .available(1), nil]
        #expect(sequence.map(ValueNotice.resolve) == [.pending, .pending, .pending, .value, .pending])
    }

    @Test func neuralEngineNotAvailablePageStaysAndLeavesOnlyWithAValue() {
        let missing = State.unavailable(.unsupportedHardware)
        let sequence: [State?] = [nil, missing, missing, .available(1)]
        #expect(sequence.map(PagePhase.live) == [.content, .unavailable(.unsupportedHardware),
                                                 .unavailable(.unsupportedHardware), .content])
        #expect(PagePhase.live(failure) == .content)
    }

    @Test func noBatteryNoteAppearsOnlyOnceTheAnswerIsInAndStays() {
        let none = battery(.unavailable(.unsupportedHardware))
        let sequence: [MetricState<EnergySnapshot>?] = [nil, .notSampled, .unavailable(.transientFailure("x")), none, none]
        #expect(sequence.map(BatteryPresence.resolve) == [.unknown, .unknown, .unknown, .absent, .absent])
    }

    @Test func thermalsBatteryTileNeverSaysNoBatteryWhileLoading() {
        let sequence: [MetricState<EnergySnapshot>?] = [nil, battery(.notSampled), battery(.unavailable(.transientFailure("x"))),
                                                        battery(.available(someBattery)), nil]
        #expect(sequence.map(BatteryPresence.resolve) == [.unknown, .unknown, .unknown, .present, .unknown])
    }

    @Test func energyReasonsAppearForLastingGapsOnly() {
        let sequence: [State?] = [nil, failure, .unavailable(.noPublicAPI), .unavailable(.noPublicAPI), .available(1)]
        #expect(sequence.map(ValueNotice.resolve) == [.pending, .pending, .notAvailable(.noPublicAPI),
                                                      .notAvailable(.noPublicAPI), .value])
    }

    @Test func cpuFrequencyReasonStaysWhileTheSourceIsMissing() {
        let sequence: [State?] = [nil, .unavailable(.awaitingBaseline), .unavailable(.unsupportedHardware), .unavailable(.unsupportedHardware)]
        #expect(sequence.map(ValueNotice.resolve) == [.pending, .pending, .notAvailable(.unsupportedHardware),
                                                      .notAvailable(.unsupportedHardware)])
    }

    @Test func thermalsReasonDisappearsWhenSensorsAnswer() {
        let sequence: [State?] = [nil, .unavailable(.unsupportedHardware), .available(1), .unavailable(.invalidDelta)]
        #expect(sequence.map(ValueNotice.resolve) == [.pending, .notAvailable(.unsupportedHardware), .value, .pending])
    }

    @Test func gpuUtilizationNoticeStaysAndGoesWithTheValue() {
        let sequence: [State?] = [nil, .unavailable(.noPublicAPI), .unavailable(.noPublicAPI), .available(1)]
        #expect(sequence.map(ValueNotice.resolve) == [.pending, .notAvailable(.noPublicAPI), .notAvailable(.noPublicAPI), .value])
    }

    @Test(arguments: ["GPU", "memory", "network"])
    func loadingDashGivesWayToValuesAndFailureBringsItBack(page: String) {
        let sequence: [State?] = [nil, .notSampled, .unavailable(.awaitingBaseline), .available(1), failure, .available(2)]
        #expect(sequence.map(ValueNotice.resolve) == [.pending, .pending, .pending, .value, .pending, .value])
    }

    @Test func processSpinnerDisappearsWithTheListOrARefusalAndReturnsAfterLeaving() {
        let sequence: [State?] = [nil, .notSampled, .available(1), failure, nil, .unavailable(.permissionDenied)]
        #expect(sequence.map { PagePhase.list($0) } == [.loading, .loading, .content, .content, .loading,
                                                        .unavailable(.permissionDenied)])
    }

    @Test func containerSpinnerDisappearsIntoTheEmptyState() {
        let sequence: [State?] = [nil, .unavailable(.notApplicable), .available(1), nil]
        #expect(sequence.map { PagePhase.list($0, emptyWhenNotApplicable: true) } == [.loading, .empty, .content, .loading])
    }

    @Test func usbSpinnerDisappearsWithTheTreeOrARefusal() {
        #expect(PagePhase.usb(State?.none, hasSnapshot: false) == .loading)
        #expect(PagePhase.usb(failure, hasSnapshot: false) == .loading)
        #expect(PagePhase.usb(State.available(1), hasSnapshot: true) == .content)
        #expect(PagePhase.usb(failure, hasSnapshot: true) == .content)
        #expect(PagePhase.usb(State.unavailable(.permissionDenied), hasSnapshot: true) == .unavailable(.permissionDenied))
    }

    @Test func machineSpinnerDisappearsIntoEmptyListOrRefusal() {
        let none = VirtualMachinesSnapshot(providers: [], machines: [])
        let sequence: [MetricState<VirtualMachinesSnapshot>?] = [
            nil, .unavailable(.awaitingBaseline), .available(none), .unavailable(.notApplicable),
            .unavailable(.permissionDenied), nil,
        ]
        #expect(sequence.map(PagePhase.machines) == [.loading, .loading, .empty, .empty,
                                                     .unavailable(.permissionDenied), .loading])
    }

    @Test func trafficSpinnerDisappearsWithDataOrARefusal() {
        func phase(_ state: State?, empty: Bool = true, built: Bool = true) -> PagePhase {
            .traffic(state, ledgerIsEmpty: empty, hasBuilt: built)
        }
        #expect(phase(nil, built: false) == .loading)
        #expect(phase(failure) == .loading)
        #expect(phase(.available(1)) == .content)
        #expect(phase(.unavailable(.permissionDenied)) == .unavailable(.permissionDenied))
        // Recorded totals stay on screen when the source goes away.
        #expect(phase(.unavailable(.permissionDenied), empty: false) == .content)
    }

    /// The App Store sandbox refuses the process list (`EPERM`) and the statistics socket. That
    /// is lasting: reported as temporary it left the Traffic page spinning for ever.
    @Test func refusedTrafficSourcesEndTheSpinner() {
        for error: Int32 in [1, 13] { // EPERM, EACCES
            let state = State.unavailable(FlowAccess.failureReason(processListError: error))
            #expect(PagePhase.traffic(state, ledgerIsEmpty: true, hasBuilt: true) == .unavailable(.permissionDenied))
        }
        #expect(FlowAccess.failureReason(processListError: 0).isTransient)
    }
}
