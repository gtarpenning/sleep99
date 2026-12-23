import SwiftUI

/// Follows a finger that taps or moves sideways, and leaves up and down to the page.
struct SidewaysDrag: ViewModifier {
    let onMove: (CGFloat) -> Void
    /// Decided by where the finger goes first; nil when it isn't down.
    @GestureState private var isSideways: Bool?

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                // Any shorter and the page can no longer be scrolled from here.
                DragGesture(minimumDistance: 16)
                    .updating($isSideways) { drag, isSideways, _ in
                        isSideways = isSideways ?? (abs(drag.translation.width) > abs(drag.translation.height))
                    }
                    .onChanged { drag in
                        if isSideways ?? (abs(drag.translation.width) > abs(drag.translation.height)) { onMove(drag.location.x) }
                    }
            )
            .simultaneousGesture(SpatialTapGesture().onEnded { onMove($0.location.x) })
            .preference(key: SidewaysDragKey.self, value: isSideways == true)
    }
}
