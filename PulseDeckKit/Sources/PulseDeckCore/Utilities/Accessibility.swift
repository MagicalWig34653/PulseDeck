import Foundation

/// Presentation rules that must hold for accessibility. They live in the core so they are tested
/// without a UI; the app only maps them to SwiftUI types.

/// An sRGB colour with alpha, components 0…1.
public struct RGBA: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    public init(white: Double, alpha: Double = 1) {
        self.init(red: white, green: white, blue: white, alpha: alpha)
    }

    /// WCAG 2 contrast ratio of this colour drawn over the opaque `surface`.
    public func contrast(on surface: RGBA) -> Double {
        let drawn = RGBA(
            red: red * alpha + surface.red * (1 - alpha),
            green: green * alpha + surface.green * (1 - alpha),
            blue: blue * alpha + surface.blue * (1 - alpha)
        )
        let (first, second) = (drawn.luminance, surface.luminance)
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    private var luminance: Double {
        // sRGB transfer function, constants from the WCAG definition of relative luminance.
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

/// A colour for light and for dark appearance.
public struct AdaptiveRGBA: Hashable, Sendable {
    public let light: RGBA
    public let dark: RGBA
}

/// Text colours that keep at least 4.5:1 on every surface of the app. The system's secondary
/// label colour reaches only about 3.9:1 in light appearance.
public enum TextPalette {
    public static let secondary = AdaptiveRGBA(light: RGBA(white: 0, alpha: 0.63), dark: RGBA(white: 1, alpha: 0.62))
    /// Bus power on USB cards: orange, darkened in light appearance.
    public static let power = AdaptiveRGBA(
        light: RGBA(red: 0.6, green: 0.3, blue: 0),
        dark: RGBA(red: 1, green: 0.62, blue: 0.04)
    )
}

/// A keyboard shortcut of the app.
public struct AppShortcut: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let command = Modifiers(rawValue: 1)
        public static let option = Modifiers(rawValue: 2)
    }

    public let key: Character
    public let modifiers: Modifiers

    /// Backspace, the key SwiftUI calls `.delete`.
    public static let deleteKey: Character = "\u{8}"

    /// ⌘1 … ⌘6, in the order of the sections in the toolbar.
    public static let sections = ["1", "2", "3", "4", "5", "6"].map { AppShortcut(key: $0, modifiers: .command) }

    public static let quitProcess = AppShortcut(key: deleteKey, modifiers: [.command, .option])

    /// Combinations macOS gives a meaning in every app (Quit, Quit and Keep Windows, …).
    public static let reservedBySystem: Set<AppShortcut> = [
        AppShortcut(key: "q", modifiers: .command),
        AppShortcut(key: "q", modifiers: [.command, .option]),
        AppShortcut(key: "w", modifiers: .command),
        AppShortcut(key: "w", modifiers: [.command, .option]),
        AppShortcut(key: "h", modifiers: .command),
        AppShortcut(key: "h", modifiers: [.command, .option]),
        AppShortcut(key: "m", modifiers: .command),
    ]
}

/// How a USB link is drawn. Shades of one colour are not enough to tell speeds apart.
public struct USBLinkStyle: Hashable, Sendable {
    public enum Hue: Hashable, Sendable { case gray, blue, teal, green, purple }

    public let hue: Hue
    public let isDashed: Bool
}

extension USBSpeed {
    public var linkStyle: USBLinkStyle {
        switch self {
        case .low, .full: USBLinkStyle(hue: .gray, isDashed: false)
        case .high: USBLinkStyle(hue: .blue, isDashed: false)
        case .superSpeed: USBLinkStyle(hue: .teal, isDashed: false)
        case .superSpeedPlus: USBLinkStyle(hue: .green, isDashed: false)
        case .superSpeedPlusBy2: USBLinkStyle(hue: .green, isDashed: true)
        case .usb4Gbps20, .usb4Gbps40, .usb4Gbps80, .usb4Gbps120: USBLinkStyle(hue: .purple, isDashed: false)
        }
    }
}

/// Where a page's inspector goes. A docked column reserves its width even while hidden, which in
/// a small window pushed the sidebar off screen.
public enum InspectorPlacement {
    /// Page (at least 345 pt) plus the inspector's ideal width (340 pt).
    public static let minimumDockedWidth = 690.0

    public static func isDocked(availableWidth: Double) -> Bool { availableWidth >= minimumDockedWidth }

    /// An undocked panel replaces the list, so it opens only when there is something to show:
    /// an empty one would ask for a selection the user cannot make. Closing is always possible.
    public static func canToggle(isDocked: Bool, hasDetails: Bool, isPresented: Bool) -> Bool {
        isDocked || hasDetails || isPresented
    }
}

extension VMResourceDraft.ApplyPlan {
    /// Return confirms only a change that leaves the machine running as it is.
    public var isDefaultAction: Bool { self == .applyNow }
}

/// Why a value of a virtual machine is missing, in the machine's terms rather than the metric's.
public enum VMMissingValue: Equatable, Sendable {
    case notReported
    case notRunning
    case other(UnavailableReason)

    public init(reason: UnavailableReason, isRunning: Bool) {
        if reason == .notApplicable {
            self = isRunning ? .notReported : .notRunning
        } else {
            self = .other(reason)
        }
    }
}

extension UnavailableReason {
    /// Only temporary: the UI shows a dash. Lasting reasons are written out next to the value.
    public var isTransient: Bool {
        switch self {
        case .awaitingBaseline, .invalidDelta, .transientFailure: true
        default: false
        }
    }
}
