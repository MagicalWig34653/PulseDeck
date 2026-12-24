import PulseDeckCore
import SwiftUI

/// The system inspector where the page has room for it; in a narrower window the same panel
/// replaces the page, only after the user asked for it, until it is closed.
struct AdaptiveInspector<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let maximumWidth: CGFloat
    var onDockingChange: (Bool) -> Void = { _ in }
    @ViewBuilder let panel: () -> Panel

    func body(content: Content) -> some View {
        // The reader takes the offered size and keeps the page's needs from widening the window.
        GeometryReader { geometry in
            if InspectorPlacement.isDocked(availableWidth: geometry.size.width) {
                content.inspector(isPresented: $isPresented) {
                    panel().inspectorColumnWidth(min: 280, ideal: 340, max: maximumWidth)
                }
            } else {
                // The panel takes the page's place. The page stays in the hierarchy (toolbar, selection,
                // scroll position) but invisible, so none of its AppKit views draw through the panel.
                ZStack {
                    content
                        .opacity(isPresented ? 0 : 1)
                        .allowsHitTesting(!isPresented)
                        .accessibilityHidden(isPresented)
                    if isPresented {
                        VStack(spacing: 0) {
                            Button {
                                isPresented = false
                            } label: {
                                Label("Close Inspector", systemImage: "xmark.circle.fill")
                                    .labelStyle(.iconOnly)
                                    .frame(width: 28, height: 28)
                            }
                            .buttonStyle(.plain)
                            .help(Text("Close Inspector"))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 8)
                            panel()
                                .frame(maxHeight: .infinity)
                        }
                    }
                }
            }
        }
        .onGeometryChange(for: Bool?.self) { geometry in
            geometry.size.width > 0 ? InspectorPlacement.isDocked(availableWidth: geometry.size.width) : nil
        } action: { docks in
            guard let docks else { return }
            // A panel that would cover the page is never opened unasked.
            if !docks { isPresented = false }
            onDockingChange(docks)
        }
    }
}
