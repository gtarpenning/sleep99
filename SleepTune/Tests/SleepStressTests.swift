import XCTest
@testable import SleepTune

final class SleepStressTests: XCTestCase {
    private let bedtime = Date().startOfDay

    /// One reading a minute, `rates` giving each five-minute slice's heart rate.
    private func readings(_ rates: [Double]) -> [SleepChartPoint] {
        rates.enumerated().flatMap { slice, rate in
            (0..<5).map { SleepChartPoint(date: bedtime.addingTimeInterval(Double(slice * 5 + $0) * 60), value: rate) }
        }
    }

    func testCountsTheTimeWellAboveUsual() {
        let stress = SleepStress(heartRate: readings([50, 54.9, 55, 70, 45, 50]), usual: 50)
        XCTAssertEqual(stress?.minutes, 10)
        XCTAssertEqual(stress?.slices.map(\.isRaised), [false, false, true, true, false, false])
        XCTAssertEqual(stress?.slices.last?.start, bedtime.addingTimeInterval(25 * 60))
    }

    func testASpikeIsNotStress() {
        var night = readings(Array(repeating: 50, count: 12))
        night[17] = SleepChartPoint(date: night[17].date, value: 140)
        XCTAssertEqual(SleepStress(heartRate: night, usual: 50)?.minutes, 0)
    }

    func testNeedsReadingsAndAUsual() {
        XCTAssertNil(SleepStress(heartRate: [], usual: 50))
        XCTAssertNil(SleepStress(heartRate: readings([50]), usual: nil))
        XCTAssertNil(SleepStress.usualHeartRate(nights(9)))
        XCTAssertEqual(SleepStress.usualHeartRate(nights(10)), 50)
    }

    func testPointsFallFromAQuarterOfAnHourToFourHours() throws {
        let stats = MetricStats(values: Array(repeating: 100, count: 30))
        XCTAssertNil(effectiveBaseline(name: NightSummary.stressKey, stats: stats))
        func points(_ minutes: Double) throws -> Double {
            try XCTUnwrap(scoreMetric(name: NightSummary.stressKey, value: minutes, monthlyAvg: nil))
        }
        XCTAssertEqual(try points(0), 1)
        XCTAssertEqual(try points(15), 1)
        XCTAssertEqual(try points(127.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(try points(300), 0)
    }

    /// Stored nights get theirs from the nights before them, and only once.
    @MainActor
    func testFillsInStoredNights() async throws {
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        var stored = nights(12)
        stored[11].stressMinutes = 95
        try await store.upsert(stored)
        let client = FixedHeartRateClient(heartRate: readings([50, 60, 60, 60]))
        try await StressHistory.fill(store, client: client)
        let minutes = try await store.records(from: .distantPast, to: Date()).map(\.stressMinutes)
        XCTAssertEqual(minutes, Array(repeating: nil, count: 10) + [15, 95])

        // What was saved during an import is worked out again.
        try await StressHistory.clear(store)
        try await StressHistory.fill(store, client: client)
        let again = try await store.records(from: .distantPast, to: Date()).map(\.stressMinutes)
        XCTAssertEqual(again, Array(repeating: nil, count: 10) + [15, 15])
    }

    private func nights(_ count: Int) -> [NightSummary] {
        (1...count).reversed().compactMap { offset in
            Calendar.current.date(byAdding: .day, value: -offset, to: Date().startOfDay).map {
                NightSummary(night: $0, score: 80, sleepScore: 80, recoveryScore: 80,
                             metrics: ["Sleep Duration": 8, "Overnight Heart Rate": 50], dayType: .weekday)
            }
        }
    }
}

private final class FixedHeartRateClient: HealthKitClient {
    private let heartRate: [SleepChartPoint]

    init(heartRate: [SleepChartPoint]) { self.heartRate = heartRate }

    override func fetchSleepingHeartRate(for date: Date) async throws -> [SleepChartPoint] { heartRate }
}
