import PulseDeckCore
import SwiftUI

/// The system inspector where the page has room for it; in a narrower window the same panel lies
/// over the trailing edge, only after the user asked for it, and takes no width while hidden.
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
                content.overlay(alignment: .trailing) {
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
                            .frame(width: InspectorPlacement.overlayWidth)
                            .frame(maxHeight: .infinity)
                            .background(.background)
                            .overlay(alignment: .leading) { Divider() }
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
