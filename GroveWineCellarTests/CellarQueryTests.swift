import Foundation
import Testing
@testable import GroveWineCellar

struct CellarQueryTests {
    private let rioja = WineRecord(name: "Hillside Red", producer: "Example Estate", vintage: 2018,
                                   region: "Rioja", varietal: "Tempranillo", color: .red, style: .still,
                                   notes: "Gift from Sam", quantity: 3, location: "Rack B", rating: 4,
                                   dateAdded: Date(timeIntervalSince1970: 300))
    private let rose = WineRecord(name: "Summer Rosé", producer: "Coast Wines", vintage: 2023,
                                  color: .rose, style: .still, quantity: 1, rating: 5,
                                  dateAdded: Date(timeIntervalSince1970: 200))
    private let fizz = WineRecord(name: "Brut Reserve", color: .white, style: .sparkling, quantity: 2,
                                  dateAdded: Date(timeIntervalSince1970: 100))
    private let finished = WineRecord(name: "Old Favourite", color: .red, style: .still, quantity: 0,
                                      dateAdded: Date(timeIntervalSince1970: 400), isArchived: true)

    private var all: [WineRecord] { [fizz, finished, rioja, rose] }

    private func names(_ query: CellarQuery) -> [String] {
        query.apply(to: all, record: { $0 }).map(\.name)
    }

    // MARK: Scope and filters

    @Test func theCellarShowsWhatIsInItNewestFirst() {
        #expect(names(CellarQuery()) == ["Hillside Red", "Summer Rosé", "Brut Reserve"])
    }

    @Test func finishedWinesHaveTheirOwnList() {
        var query = CellarQuery()
        query.scope = .finished
        #expect(names(query) == ["Old Favourite"])
    }

    @Test func colourAndStyleNarrowTheList() {
        var query = CellarQuery()
        query.color = .red
        #expect(names(query) == ["Hillside Red"])
        #expect(query.hasActiveFilters)

        query.color = nil
        query.style = .sparkling
        #expect(names(query) == ["Brut Reserve"])

        query.clearFilters()
        #expect(!query.hasActiveFilters)
        #expect(names(query).count == 3)
    }

    // MARK: Search

    @Test(arguments: ["hillside", "EXAMPLE", "rioja", "tempranillo", "sam", "rack b", "2018", "red"])
    func searchLooksAcrossTheWholeWine(text: String) {
        var query = CellarQuery()
        query.searchText = text
        #expect(names(query) == ["Hillside Red"])
    }

    @Test func searchIgnoresAccents() {
        var query = CellarQuery()
        query.searchText = "rose"
        #expect(names(query) == ["Summer Rosé"])
    }

    @Test func everyWordHasToMatch() {
        var query = CellarQuery()
        query.searchText = "example 2018"
        #expect(names(query) == ["Hillside Red"])
        query.searchText = "example 2023"
        #expect(names(query).isEmpty)
    }

    @Test func aBlankSearchMatchesEverything() {
        var query = CellarQuery()
        query.searchText = "   "
        #expect(names(query).count == 3)
    }

    // MARK: Sorting

    @Test func sortsByName() {
        var query = CellarQuery()
        query.sort = .name
        #expect(names(query) == ["Brut Reserve", "Hillside Red", "Summer Rosé"])
    }

    @Test func sortsByVintageNewestFirstWithUndatedWinesLast() {
        var query = CellarQuery()
        query.sort = .vintage
        #expect(names(query) == ["Summer Rosé", "Hillside Red", "Brut Reserve"])
    }

    @Test func sortsByRatingBestFirstWithUnratedWinesLast() {
        var query = CellarQuery()
        query.sort = .rating
        #expect(names(query) == ["Summer Rosé", "Hillside Red", "Brut Reserve"])
    }

    @Test func sortsByProducerWithUnnamedProducersLast() {
        var query = CellarQuery()
        query.sort = .producer
        #expect(names(query) == ["Summer Rosé", "Hillside Red", "Brut Reserve"])
    }

    // MARK: Totals

    @Test func theSummaryCountsWinesAndBottles() {
        #expect(CellarQuery.summary(of: [rioja, rose, fizz]) == "3 wines \u{00B7} 6 bottles")
        #expect(CellarQuery.summary(of: [rose]) == "1 wine \u{00B7} 1 bottle")
        #expect(CellarQuery.summary(of: []) == "0 wines \u{00B7} 0 bottles")
    }
}
