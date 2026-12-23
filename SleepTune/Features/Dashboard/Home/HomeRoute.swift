/// Everything that opens from the Sleep tab.
enum HomeRoute: Hashable {
    case trends
    case night
    case score(SleepIndicatorCategory)
    case yesterday
    case evening
    case tonight
    case forecast
    case metric(HomeMetric, SleepIndicatorCategory)
    case insight(InsightBehaviour)
    case autoTag(AutoTag)
    case debt
    case debtNights
    case bestBedtime
}
