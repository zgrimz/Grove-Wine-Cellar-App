import Foundation
import Testing
@testable import GroveWineCellar

struct WineRecordTests {
    // MARK: Drinking a bottle

    @Test func drinkingABottleTakesOneOff() {
        var wine = WineRecord(name: "Wine", quantity: 3)
        wine.drinkBottle()
        #expect(wine.quantity == 2)
        #expect(!wine.isArchived)
        #expect(wine.consumedDate == nil)
    }

    @Test func drinkingTheLastBottleFinishesTheWine() {
        let when = Date(timeIntervalSince1970: 1_700_000_000)
        var wine = WineRecord(name: "Wine", quantity: 1)
        wine.drinkBottle(on: when)
        #expect(wine.quantity == 0)
        #expect(wine.isArchived)
        #expect(wine.consumedDate == when)
    }

    @Test func thereIsNothingToDrinkFromAnEmptyOrFinishedWine() {
        var empty = WineRecord(name: "Wine", quantity: 0)
        empty.drinkBottle()
        #expect(empty.quantity == 0)
        #expect(!empty.isArchived)

        var finished = WineRecord(name: "Wine", quantity: 2, isArchived: true)
        finished.drinkBottle()
        #expect(finished.quantity == 2)
    }

    // MARK: Archive and restore

    @Test func archivingKeepsTheBottleCountAndRecordsNoDrinkingDate() {
        var wine = WineRecord(name: "Wine", quantity: 2)
        wine.archive()
        #expect(wine.isArchived)
        #expect(wine.quantity == 2)
        #expect(wine.consumedDate == nil)
    }

    @Test func restoringAFinishedWinePutsABottleBack() {
        var wine = WineRecord(name: "Wine", quantity: 1)
        wine.drinkBottle()
        wine.restore()
        #expect(!wine.isArchived)
        #expect(wine.consumedDate == nil)
        #expect(wine.quantity == 1)
    }

    @Test func restoringAnArchivedWineKeepsItsBottles() {
        var wine = WineRecord(name: "Wine", quantity: 4, isArchived: true)
        wine.restore()
        #expect(wine.quantity == 4)
    }

    // MARK: Drinking window

    @Test func theWindowDecidesTheStatus() {
        #expect(DrinkStatus(from: 2026, until: 2030, year: 2024) == .tooYoung(opens: 2026))
        #expect(DrinkStatus(from: 2026, until: 2030, year: 2026) == .ready)
        #expect(DrinkStatus(from: 2026, until: 2030, year: 2030) == .ready)
        #expect(DrinkStatus(from: 2026, until: 2030, year: 2031) == .pastPeak(closed: 2030))
    }

    @Test func eitherEndOfTheWindowIsEnough() {
        #expect(DrinkStatus(from: 2026, until: nil, year: 2025) == .tooYoung(opens: 2026))
        #expect(DrinkStatus(from: 2026, until: nil, year: 2040) == .ready)
        #expect(DrinkStatus(from: nil, until: 2030, year: 2020) == .ready)
        #expect(DrinkStatus(from: nil, until: 2030, year: 2031) == .pastPeak(closed: 2030))
    }

    @Test func noWindowMeansNothingToSay() {
        let status = DrinkStatus(from: nil, until: nil, year: 2026)
        #expect(status == .unknown)
        #expect(status.label == nil)
    }

    @Test func theWindowReadsAsARange() {
        #expect(WineRecord(name: "W", drinkFrom: 2024, drinkUntil: 2030).drinkWindowText == "2024\u{2013}2030")
        #expect(WineRecord(name: "W", drinkFrom: 2024, drinkUntil: 2024).drinkWindowText == "2024")
        #expect(WineRecord(name: "W", drinkFrom: 2024).drinkWindowText == "From 2024")
        #expect(WineRecord(name: "W", drinkUntil: 2030).drinkWindowText == "Until 2030")
        #expect(WineRecord(name: "W").drinkWindowText == nil)
    }

    // MARK: Stored tokens

    @Test func anUnknownStoredTokenFallsBackInsteadOfFailing() {
        #expect(WineColor.stored("purple") == .other)
        #expect(WineColor.stored(nil) == .other)
        #expect(WineStyle.stored("frozen") == .still)
        #expect(WineSweetness.stored("syrupy") == nil)
        #expect(WineSweetness.stored("off_dry") == .offDry)
    }

    /// These strings are what is stored and synced. Renaming a case must not change them.
    @Test func theStoredTokensAreFixed() {
        #expect(WineColor.allCases.map(\.rawValue) == ["red", "white", "rose", "orange", "other"])
        #expect(WineStyle.allCases.map(\.rawValue) == ["still", "sparkling", "fortified"])
        #expect(WineSweetness.allCases.map(\.rawValue) == ["dry", "off_dry", "sweet", "dessert"])
    }
}
