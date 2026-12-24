import Foundation
import Testing
@testable import GroveWineCellar

struct WineVintageTests {
    @Test(arguments: ["", "   ", "\n"])
    func aBlankVintageIsNoVintage(input: String) throws {
        #expect(try Wine.parseVintage(input) == nil)
    }

    @Test func aYearIsAccepted() throws {
        #expect(try Wine.parseVintage("2019") == 2019)
        #expect(try Wine.parseVintage(" 1982 ") == 1982)
    }

    /// 20199 is the case that used to crash the app: it doesn't fit the 16-bit field it is stored in.
    @Test(arguments: ["20199", "19", "0", "-2019", "abcd", "2019a", "99999999999999999999"])
    func anythingElseIsAnError(input: String) {
        #expect(throws: Wine.VintageError.self) { try Wine.parseVintage(input) }
    }

    @Test func nextYearIsAllowedButNotBeyond() throws {
        let thisYear = Calendar.current.component(.year, from: Date())
        #expect(try Wine.parseVintage(String(thisYear + 1)) == thisYear + 1)
        #expect(throws: Wine.VintageError.self) { try Wine.parseVintage(String(thisYear + 2)) }
    }

    @Test func everyPlausibleVintageFitsTheStoredField() {
        #expect(Int16(exactly: Wine.plausibleVintages.upperBound) != nil)
        #expect(Int16(exactly: Wine.plausibleVintages.lowerBound) != nil)
    }
}
