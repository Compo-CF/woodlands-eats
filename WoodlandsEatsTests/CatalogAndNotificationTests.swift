import XCTest


final class CatalogGuardTests: XCTestCase {
    func testRejectsTinyOrShrunkenCatalogs() {
        XCTAssertFalse(CatalogGuard.accepts(remoteCount: 0, currentCount: 4703))
        XCTAssertFalse(CatalogGuard.accepts(remoteCount: 999, currentCount: 0))
        XCTAssertFalse(CatalogGuard.accepts(remoteCount: 4000, currentCount: 4703))
        XCTAssertTrue(CatalogGuard.accepts(remoteCount: 4233, currentCount: 4703))   // ~90%
        XCTAssertTrue(CatalogGuard.accepts(remoteCount: 4703, currentCount: 4703))
        XCTAssertTrue(CatalogGuard.accepts(remoteCount: 4800, currentCount: 4703))
        XCTAssertTrue(CatalogGuard.accepts(remoteCount: 4703, currentCount: 0))
    }

    /// The bundled catalog must decode and pass its own guard (it is also what Pages serves).
    func testBundledCatalogDecodesWithUniqueIDs() throws {
        let bundle = Bundle(for: CatalogGuardTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "Restaurants", withExtension: "json"))
        struct File: Decodable { let restaurants: [Restaurant] }
        let rows = try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).restaurants
        XCTAssertTrue(CatalogGuard.accepts(remoteCount: rows.count, currentCount: rows.count))
        XCTAssertEqual(Set(rows.map(\.id)).count, rows.count, "duplicate restaurant IDs in the catalog")
    }
}

final class TierAndNotificationTests: XCTestCase {
    func testConsensusThresholds() {
        XCTAssertEqual(Tier.from(averageScore: 4.5), .s)
        XCTAssertEqual(Tier.from(averageScore: 4.49), .a)
        XCTAssertEqual(Tier.from(averageScore: 3.5), .a)
        XCTAssertEqual(Tier.from(averageScore: 2.5), .b)
        XCTAssertEqual(Tier.from(averageScore: 1.5), .c)
        XCTAssertEqual(Tier.from(averageScore: 1.0), .f)
    }

    func testNewSpotsBodyCopy() {
        XCTAssertEqual(NotificationScheduler.newSpotsBody(count: 1, sampleName: "Bosscat"),
                       "Bosscat just landed in S-Tier Eats. Be the first to rank it.")
        XCTAssertEqual(NotificationScheduler.newSpotsBody(count: 2, sampleName: "Bosscat"),
                       "Bosscat and 1 more new spot just landed. Rank them.")
        XCTAssertEqual(NotificationScheduler.newSpotsBody(count: 4, sampleName: "Bosscat"),
                       "Bosscat and 3 more new spots just landed. Rank them.")
        XCTAssertEqual(NotificationScheduler.newSpotsBody(count: 3, sampleName: nil),
                       "3 new spots just landed. Rank them.")
    }

    func testNewSpotsFireDateIsNext1130AtLeastTwoHoursOut() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Chicago")!
        func at(_ d: Int, _ h: Int, _ m: Int) -> Date {
            cal.date(from: DateComponents(year: 2027, month: 1, day: d, hour: h, minute: m))!
        }
        XCTAssertEqual(NotificationScheduler.nextNewSpotsFireDate(after: at(5, 8, 0), calendar: cal), at(5, 11, 30))
        XCTAssertEqual(NotificationScheduler.nextNewSpotsFireDate(after: at(5, 10, 0), calendar: cal), at(6, 11, 30))
        XCTAssertEqual(NotificationScheduler.nextNewSpotsFireDate(after: at(5, 20, 0), calendar: cal), at(6, 11, 30))
    }

    func testIntentSearchURLEncodesQuery() {
        let url = IntentRoute.searchURL("Chuy's & tacos")
        XCTAssertEqual(url.scheme, "stier")
        XCTAssertEqual(url.host, "search")
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value
        XCTAssertEqual(q, "Chuy's & tacos")
    }
}
