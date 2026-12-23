enum SleepSignalType: String, CaseIterable, Hashable {
    case heartRate = "HKQuantityTypeIdentifierHeartRate"
    case heartRateVariability = "HKQuantityTypeIdentifierHeartRateVariabilitySDNN"
    case overnightHRV = "HKQuantityTypeIdentifierHeartRateVariabilityRMSSD"
    case respiratoryRate = "HKQuantityTypeIdentifierRespiratoryRate"

    var displayName: String {
        switch self {
        case .heartRate:
            return "Heart Rate"
        case .heartRateVariability, .overnightHRV:
            return "HRV"
        case .respiratoryRate:
            return "Respiratory Rate"
        }
    }
}
