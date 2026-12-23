import SwiftUI

/// Follows a finger that taps or moves sideways, and leaves up and down to the page.
/// Inside a `DetailPage`, which holds still meanwhile.
struct SidewaysDrag: ViewModifier {
    let onMove: (CGFloat) -> Void
    /// The same as `onMove` unless given.
    var onTap: ((CGFloat) -> Void)?
    var onEnd: () -> Void = {}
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
            .simultaneousGesture(SpatialTapGesture().onEnded { (onTap ?? onMove)($0.location.x) })
            // Also when the system takes the finger away, which `onEnded` doesn't report.
            .onChange(of: isSideways) { was, now in
                if was == true, now == nil { onEnd() }
            }
            .preference(key: SidewaysDragKey.self, value: isSideways == true)
    }
}
