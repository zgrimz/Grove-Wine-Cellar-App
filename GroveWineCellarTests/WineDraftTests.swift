import Foundation
import Testing
@testable import GroveWineCellar

struct WineDraftTests {
    private func draft(_ edit: (inout WineDraft) -> Void = { _ in }) -> WineDraft {
        var draft = WineDraft()
        draft.name = "Hillside Red"
        edit(&draft)
        return draft
    }

    // MARK: Validation

    @Test func aFilledInDraftBecomesARecord() throws {
        let record = try draft {
            $0.producer = " Example Estate "
            $0.vintage = "2018"
            $0.region = "Rioja"
            $0.varietal = ""
            $0.color = .red
            $0.sweetness = .dry
            $0.notes = "  "
            $0.quantity = 6
            $0.location = "Rack B"
            $0.price = "24.50"
            $0.drinkFrom = "2024"
            $0.drinkUntil = "2030"
            $0.rating = 4
        }.validated()

        #expect(record.name == "Hillside Red")
        #expect(record.producer == "Example Estate")
        #expect(record.vintage == 2018)
        #expect(record.varietal == nil)
        #expect(record.notes == nil)
        #expect(record.sweetness == .dry)
        #expect(record.quantity == 6)
        #expect(record.location == "Rack B")
        #expect(record.price == 24.5)
        #expect(record.drinkFrom == 2024)
        #expect(record.drinkUntil == 2030)
        #expect(record.rating == 4)
    }

    @Test func aWineNeedsAName() {
        #expect(throws: WineDraft.ValidationError.missingName) { try draft { $0.name = "   " }.validated() }
        #expect(!draft { $0.name = " " }.hasName)
        #expect(draft().hasName)
    }

    @Test func aBadVintageIsRefused() {
        #expect(throws: WineYear.ParseError.self) { try draft { $0.vintage = "20199" }.validated() }
    }

    @Test func aWindowCannotEndBeforeItStarts() {
        #expect(throws: WineDraft.ValidationError.windowBackwards(from: 2030, until: 2024)) {
            try draft { $0.drinkFrom = "2030"; $0.drinkUntil = "2024" }.validated()
        }
    }

    @Test func editingKeepsTheWinesIdentityAndHistory() throws {
        let added = Date(timeIntervalSince1970: 1_600_000_000)
        let original = WineRecord(name: "Old Name", quantity: 2, dateAdded: added, isArchived: true,
                                  consumedDate: added)
        let edited = try draft { $0.quantity = 5 }.validated(onto: original)

        #expect(edited.id == original.id)
        #expect(edited.dateAdded == added)
        #expect(edited.isArchived)
        #expect(edited.consumedDate == added)
        #expect(edited.name == "Hillside Red")
        #expect(edited.quantity == 5)
    }

    @Test func aRecordSurvivesTheRoundTripThroughTheForm() throws {
        let original = WineRecord(name: "Hillside Red", producer: "Example Estate", vintage: 2018,
                                  region: "Rioja", varietal: "Tempranillo", color: .rose, style: .sparkling,
                                  sweetness: .offDry, notes: "Decant", quantity: 3, location: "Rack B",
                                  price: 24.5, drinkFrom: 2024, drinkUntil: 2030, rating: 5)
        #expect(try WineDraft(original).validated(onto: original) == original)
    }

    @Test func outOfRangeNumbersAreBroughtBackIn() throws {
        #expect(try draft { $0.quantity = -4 }.validated().quantity == 0)
        #expect(try draft { $0.quantity = 1_000_000 }.validated().quantity == 9999)
        #expect(try draft { $0.rating = 9 }.validated().rating == nil)
    }

    // MARK: Price

    @Test(arguments: [("24.50", 24.5), ("24,50", 24.5), ("$24.50", 24.5), ("24,50 €", 24.5), ("30", 30.0), ("0", 0.0)])
    func aPriceIsReadHoweverItIsTyped(input: String, expected: Double) throws {
        #expect(try WineDraft.parsePrice(input) == expected)
    }

    @Test(arguments: ["abc", "-5", "1.2.3", "1,234.50", "$"])
    func somethingThatIsNotAPriceIsRefused(input: String) {
        #expect(throws: WineDraft.ValidationError.invalidPrice(input)) { try WineDraft.parsePrice(input) }
    }

    @Test func aBlankPriceIsNoPrice() throws {
        #expect(try WineDraft.parsePrice("  ") == nil)
    }

    @Test func aPriceIsShownWithoutNoise() {
        #expect(WineDraft.priceText(30) == "30")
        #expect(WineDraft.priceText(24.5) == "24.50")
        #expect(WineDraft.priceText(19.99) == "19.99")
    }

    // MARK: Label scan

    private let label = RecognizedWineAttributes(name: "Scanned Name", color: .white, style: .sparkling,
                                                 sweetness: .dry, producer: "Scanned Producer",
                                                 vintage: 2020, region: "Scanned Region",
                                                 varietal: "Scanned Grape")

    @Test func aNewWineTakesEverythingTheLabelGave() {
        var draft = WineDraft()
        draft.name = "Typed before the scan"
        draft.apply(label, onlyBlanks: false)

        #expect(draft.name == "Scanned Name")
        #expect(draft.color == .white)
        #expect(draft.style == .sparkling)
        #expect(draft.sweetness == .dry)
        #expect(draft.producer == "Scanned Producer")
        #expect(draft.vintage == "2020")
        #expect(draft.region == "Scanned Region")
        #expect(draft.varietal == "Scanned Grape")
    }

    /// The bug this guards against: swapping the photo on an existing wine replaced its details.
    @Test func anEditedWineKeepsWhatItHasAndTakesOnlyTheBlanks() {
        var draft = WineDraft()
        draft.name = "My Name"
        draft.color = .red
        draft.producer = "My Producer"
        draft.vintage = ""
        draft.region = ""
        draft.apply(label, onlyBlanks: true)

        #expect(draft.name == "My Name")
        #expect(draft.color == .red)
        #expect(draft.style == .still)
        #expect(draft.producer == "My Producer")
        #expect(draft.vintage == "2020")
        #expect(draft.region == "Scanned Region")
        #expect(draft.sweetness == .dry)
    }
}
