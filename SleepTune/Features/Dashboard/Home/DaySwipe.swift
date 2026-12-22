import SwiftUI

/// Swipe sideways to go to the night before or after.
struct DaySwipe: ViewModifier {
    private static let distance = 56.0

    let onShift: (Int) -> Void
    @GestureState private var isSwiping = false

    func body(content: Content) -> some View {
        content
            // A swipe that starts on a link must not also open it.
            .disabled(isSwiping)
            .simultaneousGesture(
                DragGesture(minimumDistance: 16)
                    .updating($isSwiping) { drag, isSwiping, _ in
                        isSwiping = isSwiping || Self.isSideways(drag)
                    }
                    .onEnded { drag in
                        guard Self.isSideways(drag), abs(drag.translation.width) >= Self.distance else { return }
                        onShift(drag.translation.width < 0 ? 1 : -1)
                    }
            )
    }

    private static func isSideways(_ drag: DragGesture.Value) -> Bool {
        abs(drag.translation.width) > abs(drag.translation.height)
    }
}
