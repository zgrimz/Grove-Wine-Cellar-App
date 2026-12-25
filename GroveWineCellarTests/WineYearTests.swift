import Foundation
import Testing
@testable import GroveWineCellar

struct WineYearTests {
    @Test(arguments: ["", "   ", "\n"])
    func aBlankYearIsNoYear(input: String) throws {
        #expect(try WineYear.parse(input, as: .vintage) == nil)
    }

    @Test func aYearIsAccepted() throws {
        #expect(try WineYear.parse("2019", as: .vintage) == 2019)
        #expect(try WineYear.parse(" 1982 ", as: .vintage) == 1982)
    }

    /// 20199 is the case that used to crash the app: it didn't fit the 16-bit field it was stored in.
    @Test(arguments: ["20199", "19", "0", "-2019", "abcd", "2019a", "99999999999999999999"])
    func anythingElseIsAnError(input: String) {
        #expect(throws: WineYear.ParseError.self) { try WineYear.parse(input, as: .vintage) }
    }

    @Test func aVintageCanBeNextYearButNotBeyond() throws {
        let thisYear = WineYear.currentYear
        #expect(try WineYear.parse(String(thisYear + 1), as: .vintage) == thisYear + 1)
        #expect(throws: WineYear.ParseError.self) { try WineYear.parse(String(thisYear + 2), as: .vintage) }
    }

    @Test func aDrinkingWindowCanRunDecadesAhead() throws {
        let future = WineYear.currentYear + 40
        #expect(try WineYear.parse(String(future), as: .drinkUntil) == future)
        #expect(throws: WineYear.ParseError.self) {
            try WineYear.parse(String(WineYear.currentYear + 101), as: .drinkUntil)
        }
    }

    @Test func theErrorNamesTheFieldAndWhatWasTyped() {
        let error = WineYear.ParseError.invalid(text: "20199", field: .drinkFrom)
        #expect(error.localizedDescription.contains("20199"))
        #expect(error.localizedDescription.contains("drink from"))
    }
}
