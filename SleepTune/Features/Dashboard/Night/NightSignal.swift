import Foundation

/// The lines that can be laid over the sleep stages.
enum NightSignal: String, CaseIterable, Identifiable, Sendable {
    case heartRate = "Heart rate", hrv = "HRV", breathing = "Breathing"

    var id: Self { self }

    /// The point worth naming: the lowest heart rate, the highest HRV.
    func highlight(in curve: SignalCurve) -> SignalCurve.Point? {
        switch self {
        case .heartRate: curve.points.min { $0.value < $1.value }
        case .hrv: curve.points.max { $0.value < $1.value }
        case .breathing: nil
        }
    }
}
