import SwiftUI

struct BodyAgePage: View {
    let history: BodyAgeHistory

    var body: some View {
        let age = history.current
        DetailPage(title: "Body age") {
            BigValue(value: age.yearsText, line: age.differenceText)
            if history.points.count > 4 {
                BodyAgeChart(history: history)
                    .frame(height: 200)
                    .padding(14)
                    .dsCard()
            }
            FactCard {
                ForEach(age.parts) { BodyAgePartRow(part: $0) }
            }
            FactCard {
                MeasuredRow(text: """
                    Your averages of the last 60 days, and 30 for cardio fitness, against typical values for your age and sex. Each adds \
                    or takes off some years, up to a limit. The values are the ones Apple published for Health Age. Apple also counts \
                    its own sleep score, which other apps can't read, so this number can differ from Apple's. It is not medical advice, \
                    and it doesn't apply during pregnancy.
                    """)
            }
        }
    }
}
