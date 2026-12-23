import Foundation

extension EveningHeart {
    /// "+11", with a real minus sign.
    static func text(_ rise: Double) -> String {
        let rounded = Int(rise.rounded())
        return rounded == 0 ? "0" : rounded.formatted(.number.sign(strategy: .always())).replacing("-", with: "−")
    }
}
