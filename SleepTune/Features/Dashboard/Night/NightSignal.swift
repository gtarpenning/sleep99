import SwiftUI

/// The lines that can be laid over the sleep stages.
enum NightSignal: String, CaseIterable, Identifiable, Sendable {
    case heartRate = "Heart rate", hrv = "HRV", breathing = "Breathing"

    var id: Self { self }

    var color: Color {
        switch self {
        case .heartRate: DS.pulse
        case .hrv: DS.green
        case .breathing: DS.breath
        }
    }

    /// The value as the rest of the app writes it.
    func text(_ value: Double) -> String {
        switch self {
        case .heartRate: HomeMetric.medianHR.text(value)
        case .hrv: HomeMetric.overnightHRV.text(value)
        case .breathing: HomeMetric.breathing.text(value)
        }
    }
}
