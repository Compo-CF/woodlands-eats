import XCTest


final class SearchMatcherTests: XCTestCase {

    private func spot(_ name: String, cuisines: [Cuisine] = [.american], dishes: [String] = [],
                      area: Area = .woodlands, address: String = "1 Main St") -> Restaurant {
        Restaurant(id: UUID(), name: name, latitude: 30.16, longitude: -95.46, area: area,
                   address: address, cuisines: cuisines, priceTier: .two, isFastFood: false,
                   website: nil, phone: nil, description: "", signatureDishes: dishes)
    }

    func testNormalizeFoldsCaseAccentsAndPunctuation() {
        XCTAssertEqual(SearchMatcher.normalize("Chuy's Tex-Mex"), "chuys tex mex")
        XCTAssertEqual(SearchMatcher.normalize("Phở Saigon"), "pho saigon")
        XCTAssertEqual(SearchMatcher.normalize("T.X. BBQ"), "tx bbq")
        XCTAssertEqual(SearchMatcher.normalize("  Café   Brazil!! "), "cafe brazil")
        XCTAssertEqual(SearchMatcher.normalize("Goode Co\u{2019}s"), "goode cos")
    }

    func testBlankQueryMatchesEverything() {
        XCTAssertTrue(SearchMatcher.matches(spot("Anything"), query: ""))
        XCTAssertTrue(SearchMatcher.matches(spot("Anything"), query: "  '. "))
        XCTAssertEqual(SearchMatcher.tokens(" - "), [])
    }

    func testApostropheAndAccentInsensitiveName() {
        XCTAssertTrue(SearchMatcher.matches(spot("Chuy's"), query: "chuys"))
        XCTAssertTrue(SearchMatcher.matches(spot("Chuy's"), query: "Chuy\u{2019}s"))
        XCTAssertTrue(SearchMatcher.matches(spot("Phở Saigon"), query: "pho"))
        XCTAssertTrue(SearchMatcher.matches(spot("Crêperie"), query: "creperie"))
    }

    func testMatchesDishCuisineAreaAndAddress() {
        let r = spot("Corkscrew", cuisines: [.bbq], dishes: ["Brisket", "Jalapeño sausage"],
                     area: .spring, address: "26608 Keith St")
        XCTAssertTrue(SearchMatcher.matches(r, query: "brisket"))
        XCTAssertTrue(SearchMatcher.matches(r, query: "jalapeno"))
        XCTAssertTrue(SearchMatcher.matches(r, query: "spring"))
        XCTAssertTrue(SearchMatcher.matches(r, query: "keith"))
        XCTAssertTrue(SearchMatcher.matches(r, query: Cuisine.bbq.displayName))
    }

    func testEveryWordMustMatch() {
        let r = spot("Corkscrew", cuisines: [.bbq], dishes: ["Brisket"], area: .spring)
        XCTAssertTrue(SearchMatcher.matches(r, query: "spring brisket"))
        XCTAssertFalse(SearchMatcher.matches(r, query: "tomball brisket"))
        XCTAssertFalse(SearchMatcher.matches(r, query: "sushi"))
    }

    func testSquashedNameMatches() {
        XCTAssertTrue(SearchMatcher.matches(spot("Blue Bonnet Cafe"), query: "bluebonnet"))
    }

    func testRankedPutsNameHitsFirstAndKeepsOrderOtherwise() {
        let a = spot("Taco Haven", dishes: ["Brisket taco"])
        let b = spot("Brisket House")
        let c = spot("The Brisket Bar")
        let d = spot("Nope")
        let out = SearchMatcher.ranked([a, d, c, b], query: "brisket")
        XCTAssertEqual(out.map(\.name), ["Brisket House", "The Brisket Bar", "Taco Haven"])
    }

    func testRankedExactBeatsPrefix() {
        let a = spot("Torchy's Tacos Express")
        let b = spot("Torchy's Tacos")
        XCTAssertEqual(SearchMatcher.ranked([a, b], query: "torchys tacos").first?.name, "Torchy's Tacos")
    }
}
