import SwiftUI

struct SwatchLabelStyle: LabelStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .imageScale(.small)
                .foregroundStyle(color)
            configuration.title
        }
    }
}
