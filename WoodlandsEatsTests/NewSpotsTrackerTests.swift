import XCTest


final class NewSpotsTrackerTests: XCTestCase {
    private let day: TimeInterval = 86_400
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testFirstUpdateSeedsSilently() {
        var t = NewSpotsTracker()
        let ids = (0..<100).map { _ in UUID() }
        XCTAssertEqual(t.update(catalogIDs: ids, now: t0), [])
        XCTAssertTrue(t.isSeeded)
        XCTAssertEqual(t.recentIDs(now: t0), [])
    }

    func testEmptyCatalogDoesNotSeed() {
        var t = NewSpotsTracker()
        XCTAssertEqual(t.update(catalogIDs: [], now: t0), [])
        XCTAssertFalse(t.isSeeded)
    }

    func testNewIDsAreReportedOnceAndListedNewestFirst() {
        var t = NewSpotsTracker()
        let base = (0..<10).map { _ in UUID() }
        t.update(catalogIDs: base, now: t0)
        let a = UUID(), b = UUID()
        XCTAssertEqual(t.update(catalogIDs: base + [a], now: t0.addingTimeInterval(day)), [a])
        XCTAssertEqual(t.update(catalogIDs: base + [a, b], now: t0.addingTimeInterval(2 * day)), [b])
        XCTAssertEqual(t.update(catalogIDs: base + [a, b], now: t0.addingTimeInterval(3 * day)), [])
        XCTAssertEqual(t.recentIDs(now: t0.addingTimeInterval(3 * day)), [b, a])
    }

    func testWindowExpiresAfter30Days() {
        var t = NewSpotsTracker()
        let base = [UUID()]
        t.update(catalogIDs: base, now: t0)
        let a = UUID()
        t.update(catalogIDs: base + [a], now: t0)
        XCTAssertEqual(t.recentIDs(now: t0.addingTimeInterval(29 * day)), [a])
        XCTAssertEqual(t.recentIDs(now: t0.addingTimeInterval(31 * day)), [])
    }

    func testRemovedThenReaddedIsNotNewAgain() {
        var t = NewSpotsTracker()
        let a = UUID(), b = UUID()
        t.update(catalogIDs: [a, b], now: t0)
        t.update(catalogIDs: [a], now: t0.addingTimeInterval(day))
        XCTAssertEqual(t.update(catalogIDs: [a, b], now: t0.addingTimeInterval(2 * day)), [])
    }

    func testStorePersists() {
        let d = UserDefaults(suiteName: "NewSpotsTests-\(UUID().uuidString)")!
        let base = [UUID(), UUID()]
        XCTAssertEqual(NewSpotsStore.ingest(catalogIDs: base, now: t0, d), [])
        let a = UUID()
        XCTAssertEqual(NewSpotsStore.ingest(catalogIDs: base + [a], now: t0.addingTimeInterval(day), d), [a])
        XCTAssertEqual(NewSpotsStore.load(d).recentIDs(now: t0.addingTimeInterval(2 * day)), [a])
    }
}
