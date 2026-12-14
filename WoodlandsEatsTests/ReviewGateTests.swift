import XCTest


final class ReviewGateTests: XCTestCase {
    private let day: TimeInterval = 86_400
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func gate(launches: Int, firstOpenDaysAgo: Double?, lastAskedDaysAgo: Double? = nil,
                      version: String? = nil, now: Date) -> ReviewGate {
        var s = ReviewGate.State()
        s.launchCount = launches
        s.firstOpen = firstOpenDaysAgo.map { now.addingTimeInterval(-$0 * day) }
        s.lastAsked = lastAskedDaysAgo.map { now.addingTimeInterval(-$0 * day) }
        s.lastAskedVersion = version
        return ReviewGate(state: s)
    }

    func testFreshInstallIsNeverEligible() {
        var g = ReviewGate(state: .init())
        g.recordLaunch(now: t0)
        XCTAssertFalse(g.isEligible(now: t0, rankedCount: 50, appVersion: "3.2"))
    }

    func testNeedsSecondLaunchTwoDaysAndFiveRanks() {
        let now = t0
        XCTAssertTrue(gate(launches: 2, firstOpenDaysAgo: 2, now: now).isEligible(now: now, rankedCount: 5, appVersion: "3.2"))
        XCTAssertFalse(gate(launches: 1, firstOpenDaysAgo: 10, now: now).isEligible(now: now, rankedCount: 20, appVersion: "3.2"))
        XCTAssertFalse(gate(launches: 5, firstOpenDaysAgo: 1.9, now: now).isEligible(now: now, rankedCount: 20, appVersion: "3.2"))
        XCTAssertFalse(gate(launches: 5, firstOpenDaysAgo: 10, now: now).isEligible(now: now, rankedCount: 4, appVersion: "3.2"))
    }

    func testOncePerVersion() {
        let now = t0
        let g = gate(launches: 9, firstOpenDaysAgo: 400, lastAskedDaysAgo: 200, version: "3.2", now: now)
        XCTAssertFalse(g.isEligible(now: now, rankedCount: 30, appVersion: "3.2"))
        XCTAssertTrue(g.isEligible(now: now, rankedCount: 30, appVersion: "3.3"))
    }

    func test120DayFloorAcrossVersions() {
        let now = t0
        let g = gate(launches: 9, firstOpenDaysAgo: 400, lastAskedDaysAgo: 119, version: "3.1", now: now)
        XCTAssertFalse(g.isEligible(now: now, rankedCount: 30, appVersion: "3.2"))
        let later = gate(launches: 9, firstOpenDaysAgo: 400, lastAskedDaysAgo: 121, version: "3.1", now: now)
        XCTAssertTrue(later.isEligible(now: now, rankedCount: 30, appVersion: "3.2"))
    }

    func testRecordLaunchKeepsFirstOpen() {
        var g = ReviewGate(state: .init())
        g.recordLaunch(now: t0)
        g.recordLaunch(now: t0.addingTimeInterval(3 * day))
        XCTAssertEqual(g.state.launchCount, 2)
        XCTAssertEqual(g.state.firstOpen, t0)
        XCTAssertTrue(g.isEligible(now: t0.addingTimeInterval(3 * day), rankedCount: 5, appVersion: "3.2"))
    }

    func testStoreRoundTrip() {
        let d = UserDefaults(suiteName: "ReviewGateTests-\(UUID().uuidString)")!
        ReviewGateStore.recordLaunch(now: t0, d)
        ReviewGateStore.recordLaunch(now: t0.addingTimeInterval(3 * day), d)
        let loaded = ReviewGateStore.load(d)
        XCTAssertEqual(loaded.state.launchCount, 2)
        XCTAssertEqual(loaded.state.firstOpen, t0)
        XCTAssertTrue(ReviewGateStore.isEligible(rankedCount: 6, now: t0.addingTimeInterval(3 * day), d))
        ReviewGateStore.recordAsked(now: t0.addingTimeInterval(3 * day), d)
        XCTAssertFalse(ReviewGateStore.isEligible(rankedCount: 6, now: t0.addingTimeInterval(4 * day), d))
    }
}
