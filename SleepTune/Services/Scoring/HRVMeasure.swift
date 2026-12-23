import Foundation

/// There are two kinds of HRV: the few SDNN spot checks every watch takes, and
/// RMSSD all night long from newer ones. Their numbers can't be compared, so a
/// night is always read against nights of the same kind.
enum HRVMeasure {
    static let spotChecks = "HRV"
    static let overnight = OvernightHRV.metricName

    /// The kind to use for a night: overnight once enough nights before it have it.
    static func key(for values: [String: Double], past: [NightSummary]) -> String {
        guard values[overnight] != nil else { return spotChecks }
        let isKnown = past.count { $0.metrics[overnight] != nil } >= UsualRange.minimumNights
        return isKnown || values[spotChecks] == nil ? overnight : spotChecks
    }

    static func value(in values: [String: Double], past: [NightSummary]) -> Double? {
        values[key(for: values, past: past)]
    }

    /// The kind to use for all of `nights` at once.
    static func key(across nights: [NightSummary], minimum: Int = 30) -> String {
        nights.count { $0.metrics[overnight] != nil } >= minimum ? overnight : spotChecks
    }

    /// `values` with only the kind of HRV that is used.
    static func shown(_ values: [String: Double], past: [NightSummary]) -> [String: Double] {
        var values = values
        values[key(for: values, past: past) == overnight ? spotChecks : overnight] = nil
        return values
    }

    /// `shown`, without the peak when the whole night is known: one spot check
    /// says nothing that the night's middle doesn't say better.
    static func scored(_ values: [String: Double], past: [NightSummary]) -> [String: Double] {
        var values = shown(values, past: past)
        if values[overnight] != nil { values["Peak HRV"] = nil }
        return values
    }
}
