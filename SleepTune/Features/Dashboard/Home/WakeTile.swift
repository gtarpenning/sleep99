import SwiftUI

struct WakeTile: View {
    let wake: WakeSummary

    var body: some View {
        HomeTile(title: "Woke", value: wake.headline, detail: wake.detail) { EmptyView() }
    }
}
