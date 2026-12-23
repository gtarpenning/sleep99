import Foundation
import SwiftUI

/// Every metric the Trends screen can chart, with how to read it off a night.
enum TrendMetric: String, CaseIterable, Identifiable, Codable, Sendable {
    case score, sleepingHR, hrv, overnightHRV, respiratoryRate, duration, deep, rem, efficiency
    case sleepStress, wakeLead
    case steps, exercise, flights, peakHR, vo2Max

    var id: String { rawValue }

    var title: String {
        switch self {
        case .score:           return "Score"
        case .sleepingHR:      return "Sleeping HR"
        case .hrv:             return "HRV"
        case .overnightHRV:    return "HRV all night"
        case .respiratoryRate: return "Resp. rate"
        case .duration:        return "Duration"
        case .deep:            return "Deep"
        case .rem:             return "REM"
        case .efficiency:      return "Efficiency"
        case .sleepStress:     return "Sleep stress"
        case .wakeLead:        return "Before alarm"
        case .steps:           return "Steps"
        case .exercise:        return "Exercise"
        case .flights:         return "Flights"
        case .peakHR:          return "Peak HR"
        case .vo2Max:          return "VO₂ max"
        }
    }

    var unit: String {
        switch self {
        case .score, .steps, .flights: return ""
        case .sleepingHR, .peakHR: return "bpm"
        case .hrv, .overnightHRV: return "ms"
        case .respiratoryRate: return "br/min"
        case .duration:        return "h"
        case .deep, .rem, .exercise, .sleepStress, .wakeLead: return "min"
        case .efficiency:      return "%"
        case .vo2Max:          return "mL/kg/min"
        }
    }

    /// Activity metrics describe the *previous day*; sleep metrics the night.
    var isActivity: Bool {
        switch self {
        case .steps, .exercise, .flights, .peakHR, .vo2Max: return true
        default: return false
        }
    }

    /// Something done during a single day, as opposed to a slow-moving level
    /// such as VO₂ max. Its effect on sleep is read off that same night.
    var isDailyActivity: Bool { isActivity && self != .vo2Max }

    var lowerIsBetter: Bool {
        switch self {
        case .sleepingHR, .respiratoryRate, .sleepStress: return true
        default: return false
        }
    }

    var color: Color {
        switch self {
        case .score:           return DS.purple
        case .sleepingHR:      return Color(red: 1.0, green: 0.36, blue: 0.42)
        case .hrv:             return Color(red: 0.36, green: 0.9, blue: 0.62)
        case .overnightHRV:    return Color(red: 0.2, green: 0.75, blue: 0.7)
        case .respiratoryRate: return Color(red: 0.45, green: 0.7, blue: 1.0)
        case .duration:        return DS.sleepArc
        case .deep:            return DS.stageColor(for: .asleepDeep)
        case .rem:             return DS.stageColor(for: .asleepREM)
        case .efficiency:      return DS.consistencyArc
        case .sleepStress:     return Color(red: 0.95, green: 0.77, blue: 0.06)
        case .wakeLead:        return Color(red: 1.0, green: 0.55, blue: 0.8)
        case .steps:           return Color(red: 1.0, green: 0.62, blue: 0.04)
        case .exercise:        return Color(red: 1.0, green: 0.42, blue: 0.42)
        case .flights:         return Color(red: 0.72, green: 0.85, blue: 0.3)
        case .peakHR:          return Color(red: 1.0, green: 0.27, blue: 0.23)
        case .vo2Max:          return Color(red: 0.15, green: 0.85, blue: 0.88)
        }
    }

    func value(from n: NightSummary) -> Double? {
        switch self {
        case .score:           return n.score > 0 ? n.score : nil
        case .sleepingHR:      return n.avgHR
        case .hrv:             return n.hrv
        case .overnightHRV:    return n.metrics[OvernightHRV.metricName]
        case .respiratoryRate: return n.respiratoryRate
        case .duration:        return n.durationHours
        case .deep:            return n.deepMinutes
        case .rem:             return n.remMinutes
        case .efficiency:      return n.efficiencyPercent
        case .sleepStress:     return n.stressMinutes
        // Derived: present only on nights run through `WakeTiming.annotate`.
        case .wakeLead:        return n.metrics[WakeTiming.leadMetricName]
        case .steps:           return n.steps
        case .exercise:        return n.exerciseMinutes
        case .flights:         return n.flights
        case .peakHR:          return n.peakHR
        case .vo2Max:          return n.vo2Max
        }
    }

    func format(_ v: Double) -> String {
        switch self {
        case .score, .deep, .rem, .exercise, .sleepingHR, .peakHR, .hrv, .overnightHRV, .sleepStress, .wakeLead:
            return "\(Int(v.rounded()))\(unit.isEmpty ? "" : " " + unit)"
        case .steps, .flights:
            return v.formatted(.number.precision(.fractionLength(0)))
        case .duration:
            return DurationText.hoursMinutes(v)
        case .efficiency:
            return "\(Int(v.rounded()))%"
        case .respiratoryRate, .vo2Max:
            return "\(v.formatted(.number.precision(.fractionLength(1)))) \(unit)"
        }
    }

    /// Unit-free form for a chart axis shared by several metrics, where the
    /// label's colour already says which metric it belongs to.
    func axisText(_ v: Double) -> String {
        switch self {
        case .duration, .steps, .efficiency:
            return format(v)
        case .respiratoryRate, .vo2Max:
            return v.formatted(.number.precision(.fractionLength(1)))
        default:
            return "\(Int(v.rounded()))"
        }
    }

    static let sleepMetrics: [TrendMetric] = [.score, .sleepingHR, .hrv, .overnightHRV, .sleepStress, .respiratoryRate, .duration, .deep, .rem, .efficiency, .wakeLead]
    static let activityMetrics: [TrendMetric] = [.steps, .exercise, .flights, .peakHR, .vo2Max]
}

enum TrendRange: String, CaseIterable, Identifiable, Codable, Sendable {
    case oneMonth = "1M", threeMonths = "3M", sixMonths = "6M", oneYear = "1Y", all = "All"
    var id: String { rawValue }
    var days: Int? {
        switch self {
        case .oneMonth: return 30
        case .threeMonths: return 90
        case .sixMonths: return 180
        case .oneYear: return 365
        case .all: return nil
        }
    }
    /// Ranges long enough that daily dots become noise; the chart shows monthly means instead.
    var usesMonthlyBuckets: Bool { self == .oneYear || self == .all }
    var rollingWindow: Int { self == .oneMonth ? 7 : 14 }
}

enum DayTypeFilter: String, CaseIterable, Identifiable, Codable, Sendable {
    case all = "All", weekday = "Wd", weekend = "We"
    var id: String { rawValue }
    func includes(_ n: NightSummary) -> Bool {
        switch self {
        case .all: return true
        case .weekday: return n.dayType == .weekday
        case .weekend: return n.dayType == .weekend
        }
    }
}
