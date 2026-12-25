import Foundation
import Testing
@testable import GroveWineCellar

/// The text a cellar row shows under a wine's name.
struct WineRowViewTests {
    @Test func theDetailLineListsWhatTheWineHas() {
        let full = WineRecord(name: "W", vintage: 2018, region: "Rioja", color: .red, style: .still)
        #expect(WineRowView.detailLine(for: full) == "Red \u{00B7} 2018 \u{00B7} Rioja")

        let bare = WineRecord(name: "W", color: .white, style: .still)
        #expect(WineRowView.detailLine(for: bare) == "White")
    }

    @Test func theStyleIsNamedOnlyWhenItIsNotStill() {
        let fizz = WineRecord(name: "W", vintage: 2020, color: .rose, style: .sparkling)
        #expect(WineRowView.detailLine(for: fizz) == "Rosé \u{00B7} Sparkling \u{00B7} 2020")
    }

    @Test func theWindowIsMentionedOnlyWhenThereIsSomethingToActOn() {
        let wine = WineRecord(name: "W", drinkFrom: 2026, drinkUntil: 2030)
        #expect(WineRowView.windowNote(for: wine, in: 2024) == "Hold until 2026")
        #expect(WineRowView.windowNote(for: wine, in: 2028) == nil)
        #expect(WineRowView.windowNote(for: wine, in: 2032) == "Past its window (2030)")
        #expect(WineRowView.windowNote(for: WineRecord(name: "W"), in: 2028) == nil)
    }
}
