import Foundation
import Testing
@testable import PulseDeckCore

@Suite struct AccessibilityTests {
    /// Surfaces secondary text sits on, as measured on the screenshots (window, card, sidebar).
    private let lightSurfaces = [RGBA(white: 1), RGBA(white: 0.96), RGBA(white: 0.93)]
    private let darkSurfaces = [RGBA(white: 0.08), RGBA(white: 0.12), RGBA(white: 0.17)]

    @Test func secondaryTextReachesAAContrast() {
        for surface in lightSurfaces {
            #expect(TextPalette.secondary.light.contrast(on: surface) >= 4.5)
        }
        for surface in darkSurfaces {
            #expect(TextPalette.secondary.dark.contrast(on: surface) >= 4.5)
        }
    }

    @Test func powerValuesReachAAContrast() {
        for surface in lightSurfaces {
            #expect(TextPalette.power.light.contrast(on: surface) >= 4.5)
        }
        for surface in darkSurfaces {
            #expect(TextPalette.power.dark.contrast(on: surface) >= 4.5)
        }
    }

    @Test func contrastMatchesWCAGReferencePoints() {
        #expect(abs(RGBA(white: 0).contrast(on: RGBA(white: 1)) - 21) < 0.01)
        #expect(abs(RGBA(white: 1).contrast(on: RGBA(white: 1)) - 1) < 0.01)
    }

    @Test func sectionShortcutsAreCommandOneToSix() {
        #expect(AppShortcut.sections.map(\.key) == ["1", "2", "3", "4", "5", "6"])
        #expect(AppShortcut.sections.allSatisfy { $0.modifiers == .command })
    }

    @Test func noShortcutShadowsASystemShortcut() {
        for shortcut in AppShortcut.sections + [AppShortcut.quitProcess] {
            #expect(!AppShortcut.reservedBySystem.contains(shortcut))
        }
    }

    @Test func everyUSBLegendEntryLooksDifferentWithoutRelyingOnShade() {
        let entries: [USBSpeed] = [.full, .high, .superSpeed, .superSpeedPlus, .superSpeedPlusBy2, .usb4Gbps40]
        #expect(Set(entries.map(\.linkStyle)).count == entries.count)
        #expect(USBSpeed.superSpeedPlus.linkStyle.isDashed != USBSpeed.superSpeedPlusBy2.linkStyle.isDashed)
    }

    @Test func stoppingAMachineIsNeverTheDefaultButton() {
        #expect(VMResourceDraft.ApplyPlan.applyNow.isDefaultAction)
        #expect(!VMResourceDraft.ApplyPlan.stopApplyAndStart.isDefaultAction)
        #expect(!VMResourceDraft.ApplyPlan.waitForTransition.isDefaultAction)
    }

    @Test func inspectorDocksOnlyWhereThePageStillFits() {
        // 480 pt is what the smallest window leaves beside the sidebar.
        #expect(!InspectorPlacement.isDocked(availableWidth: 480))
        #expect(InspectorPlacement.isDocked(availableWidth: 720))
    }

    @Test func aNarrowPageNeverHidesItsListForAnEmptyPanel() {
        #expect(!InspectorPlacement.canToggle(isDocked: false, hasDetails: false, isPresented: false))
        #expect(InspectorPlacement.canToggle(isDocked: false, hasDetails: true, isPresented: false))
        #expect(InspectorPlacement.canToggle(isDocked: false, hasDetails: false, isPresented: true))
        // Beside the list an empty panel hides nothing.
        #expect(InspectorPlacement.canToggle(isDocked: true, hasDetails: false, isPresented: false))
    }

    @Test func lastingReasonsAreExplainedOnScreen() {
        #expect(!UnavailableReason.unsupportedHardware.isTransient)
        #expect(!UnavailableReason.noPublicAPI.isTransient)
        #expect(UnavailableReason.awaitingBaseline.isTransient)
        #expect(UnavailableReason.transientFailure("x").isTransient)
    }

    @Test func aMissingMachineValueSaysWhy() {
        #expect(VMMissingValue(reason: .notApplicable, isRunning: true) == .notReported)
        #expect(VMMissingValue(reason: .notApplicable, isRunning: false) == .notRunning)
        #expect(VMMissingValue(reason: .permissionDenied, isRunning: true) == .other(.permissionDenied))
    }
}

/// Reads the app sources, so a new page cannot fall back to the faint system colour.
@Suite struct UnavailableNoticeContrastTests {
    @Test func everyUnavailableNoticeUsesTheReadableSecondaryColor() throws {
        let app = URL(fileURLWithPath: #filePath)
            .appendingPathComponent("../../../../PulseDeck").standardizedFileURL
        let files = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        var notices = 0
        var faint: [String] = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for notice in source.components(separatedBy: "ContentUnavailableView {").dropFirst() {
                guard let description = Self.block(after: "description:", in: notice) else { continue }
                notices += 1
                if !description.contains("readableSecondary") { faint.append(file.lastPathComponent) }
            }
        }
        #expect(notices > 10)
        #expect(faint == [])
    }

    /// The braces following `label`, including nested ones.
    private static func block(after label: String, in source: String) -> Substring? {
        guard let start = source.range(of: label)?.upperBound else { return nil }
        var depth = 0
        for index in source[start...].indices {
            if source[index] == "{" { depth += 1 }
            if source[index] == "}" {
                depth -= 1
                if depth == 0 { return source[start...index] }
            }
        }
        return nil
    }
}
