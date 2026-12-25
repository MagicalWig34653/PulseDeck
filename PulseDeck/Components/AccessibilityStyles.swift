import AppKit
import PulseDeckCore
import SwiftUI

extension RGBA {
    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha) }
}

extension AdaptiveRGBA {
    var color: Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark.nsColor : light.nsColor
        })
    }
}

/// Secondary text with at least 4.5:1 contrast. On a selected row it falls back to the system
/// style, which turns light on the accent colour.
struct ReadableSecondaryStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        environment.backgroundProminence == .increased
            ? AnyShapeStyle(HierarchicalShapeStyle.secondary)
            : AnyShapeStyle(TextPalette.secondary.color)
    }
}

extension ShapeStyle where Self == ReadableSecondaryStyle {
    static var readableSecondary: ReadableSecondaryStyle { ReadableSecondaryStyle() }
}

extension ShapeStyle where Self == Color {
    static var readablePower: Color { TextPalette.power.color }
}

extension AppShortcut {
    var swiftUI: KeyboardShortcut {
        var flags: EventModifiers = []
        if modifiers.contains(.command) { flags.insert(.command) }
        if modifiers.contains(.option) { flags.insert(.option) }
        return KeyboardShortcut(KeyEquivalent(key), modifiers: flags)
    }
}
