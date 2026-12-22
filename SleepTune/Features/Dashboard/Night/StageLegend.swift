import SwiftUI

struct StageLegend: View {
    let stages: [SleepStage]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(stages, id: \.self) { stage in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(DS.stageColor(for: stage))
                        .frame(width: 9, height: 9)
                    Text(stage.displayName)
                }
            }
        }
    }
}
