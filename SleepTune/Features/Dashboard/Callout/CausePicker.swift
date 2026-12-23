import SwiftUI

/// What could have been behind a night, to be ticked.
struct CausePicker: View {
    let causes: [String]
    let date: Date
    let tagStore: SleepTagStore
    let onToggle: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(causes, id: \.self) { name in
                TagPill(name: name, isActive: tagStore.tag(named: name).map { tagStore.isActive($0, for: date) } ?? false) {
                    onToggle(name)
                }
            }
        }
    }
}
