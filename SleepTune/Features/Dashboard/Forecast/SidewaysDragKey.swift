import SwiftUI

/// Tells the page to hold still while a finger moves sideways on something in it.
struct SidewaysDragKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
