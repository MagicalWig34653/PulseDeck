import PulseDeckCore
import SwiftUI

/// The system inspector where the page has room for it; in a narrower window the same panel lies
/// over the trailing edge while it is shown, and takes no width while it is hidden.
struct AdaptiveInspector<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let maximumWidth: CGFloat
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
                        panel()
                            .frame(width: InspectorPlacement.overlayWidth)
                            .frame(maxHeight: .infinity)
                            .background(.background)
                            .overlay(alignment: .leading) { Divider() }
                    }
                }
            }
        }
    }
}
