import SwiftUI

/// Opens its page once there is something on it.
struct BodyRow<Pill: View>: View {
    let route: BodyRoute?
    let icon: String
    let name: String
    let subtitle: String
    @ViewBuilder let pill: Pill

    var body: some View {
        if let route {
            NavigationLink(value: route) { IconRow(icon: icon, name: name, subtitle: subtitle) { pill } }
                .buttonStyle(.plain)
        } else {
            IconRow(icon: icon, name: name, subtitle: subtitle, opens: false) { pill }
        }
    }
}
