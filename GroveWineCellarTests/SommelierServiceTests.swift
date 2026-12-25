import Foundation
import Testing
@testable import GroveWineCellar

struct SommelierServiceTests {
    private let red = WineRecord(name: "Hillside Red", producer: "Example Estate", vintage: 2018,
                                 region: "Rioja", varietal: "Tempranillo", color: .red, style: .still,
                                 sweetness: .dry, notes: "Decant for an hour", quantity: 3,
                                 drinkFrom: 2024, drinkUntil: 2030, rating: 4)
    private let white = WineRecord(name: "Coastal White", color: .white, style: .still)
    private let archived = WineRecord(name: "Finished Bottle", color: .red, style: .still, isArchived: true)
    private let empty = WineRecord(name: "No Bottles Left", color: .red, style: .still, quantity: 0)

    // MARK: Candidates

    @Test func anEmptyCellarIsRefusedBeforeAnythingIsSent() {
        #expect(throws: SommelierError.emptyCellar) {
            try SommelierService.candidates(from: [], preferredColor: nil)
        }
        #expect(throws: SommelierError.emptyCellar) {
            try SommelierService.candidates(from: [archived], preferredColor: nil)
        }
    }

    @Test func aColourWithNoWinesIsRefused() {
        #expect(throws: SommelierError.noWinesOfColor(.rose)) {
            try SommelierService.candidates(from: [red, white], preferredColor: .rose)
        }
    }

    @Test func archivedWinesAreNeverOffered() throws {
        let candidates = try SommelierService.candidates(from: [red, white, archived], preferredColor: nil)
        #expect(candidates.map(\.id) == [red.id, white.id])
    }

    @Test func aWineWithNoBottlesLeftIsNeverOffered() throws {
        let candidates = try SommelierService.candidates(from: [red, empty], preferredColor: nil)
        #expect(candidates.map(\.id) == [red.id])
        #expect(throws: SommelierError.emptyCellar) {
            try SommelierService.candidates(from: [empty], preferredColor: nil)
        }
    }

    @Test func aPreferredColourNarrowsTheChoice() throws {
        let candidates = try SommelierService.candidates(from: [red, white, archived], preferredColor: .red)
        #expect(candidates.map(\.id) == [red.id])
    }

    // MARK: Request

    @Test func theInventoryListsWhatEachWineHas() {
        let inventory = SommelierService.formatInventory([red, white])
        #expect(inventory.contains("ID: \(red.id.uuidString)"))
        #expect(inventory.contains("Producer: Example Estate"))
        #expect(inventory.contains("Vintage: 2018"))
        #expect(inventory.contains("Sweetness: Dry"))
        #expect(inventory.contains("Color: Red"))
        #expect(inventory.contains("Drinking window: 2024\u{2013}2030"))
        #expect(inventory.contains("Bottles: 3"))
        #expect(inventory.contains("Owner's rating: 4/5"))
        #expect(inventory.contains("Notes: Decant for an hour"))
        #expect(inventory.contains("\n---\n"))

        let whiteEntry = SommelierService.formatInventory([white])
        #expect(!whiteEntry.contains("Producer:"))
        #expect(!whiteEntry.contains("Vintage:"))
        #expect(!whiteEntry.contains("Drinking window:"))
        #expect(!whiteEntry.contains("rating"))
    }

    @Test func theRequestCarriesTheQueryAndTheInventory() {
        let request = SommelierService.request(query: "roast lamb", candidates: [red], pairingType: .food,
                                               modelID: "some-model", timeout: 60)
        #expect(request.userText.contains("roast lamb"))
        #expect(request.userText.contains(red.id.uuidString))
        #expect(request.userText.contains("dish"))
        #expect(request.image == nil)

        let occasion = SommelierService.request(query: "an anniversary", candidates: [red],
                                                pairingType: .occasion, modelID: "some-model", timeout: 60)
        #expect(occasion.userText.contains("occasion"))
        #expect(occasion.systemPrompt.contains("occasion"))
    }

    // MARK: Answer

    @Test func readsAFullRecommendation() throws {
        let recommendation = try SommelierService.recommendation(from: [
            "recommendedWine": ["id": red.id.uuidString, "name": "Hillside Red",
                                "producer": "Example Estate", "vintage": "2018"],
            "whyThisPair": ["Firm tannin meets the fat.", ""],
            "pairingConfidence": 9,
            "betterPairingRecommendation": NSNull(),
        ])
        #expect(recommendation.recommendedWine.id == red.id.uuidString)
        #expect(recommendation.recommendation == "Hillside Red 2018")
        #expect(recommendation.whyThisPair == ["Firm tannin meets the fat."])
        #expect(recommendation.pairingConfidence == 9)
        #expect(recommendation.betterPairingRecommendation == nil)
    }

    @Test func aWineWithNoProducerOrVintageStillDecodes() throws {
        let recommendation = try SommelierService.recommendation(from: [
            "recommendedWine": ["id": white.id.uuidString, "name": "Coastal White",
                                "producer": NSNull(), "vintage": NSNull()] as [String: Any],
            "whyThisPair": ["Bright acidity."],
            "pairingConfidence": 6,
            "betterPairingRecommendation": ["wine": "Chablis", "explanation": "More mineral."],
        ])
        #expect(recommendation.recommendedWine.producer == nil)
        #expect(recommendation.recommendation == "Coastal White")
        #expect(recommendation.betterPairingRecommendation?.wine == "Chablis")
    }

    @Test(arguments: [(0, 1), (-3, 1), (11, 10), (250, 10), (7, 7)])
    func confidenceIsKeptWithinOneToTen(given: Int, expected: Int) throws {
        let recommendation = try SommelierService.recommendation(from: [
            "recommendedWine": ["id": "x", "name": "Wine", "producer": NSNull(), "vintage": NSNull()]
                as [String: Any],
            "whyThisPair": [String](),
            "pairingConfidence": given,
            "betterPairingRecommendation": NSNull(),
        ])
        #expect(recommendation.pairingConfidence == expected)
    }

    @Test func anAnswerMissingTheWineIsUnusable() {
        #expect(throws: AIRequestError.noUsableAnswer) {
            try SommelierService.recommendation(from: ["whyThisPair": ["Because."], "pairingConfidence": 5])
        }
    }
}

struct SommelierMatchTests {
    private let red = WineRecord(name: "Hillside Red")
    private let rose = WineRecord(name: "Summer Rosé")

    private func recommended(id: String, name: String) -> WineRecommendation.RecommendedWine {
        WineRecommendation.RecommendedWine(name: name, producer: nil, vintage: nil, id: id)
    }

    @Test func aRecommendationIsMatchedByItsID() {
        let match = SommelierViewModel.match(recommended(id: rose.id.uuidString, name: "Something Else"),
                                             in: [red, rose])
        #expect(match == rose.id)
    }

    @Test func anIDTheCellarDoesNotHaveFallsBackToTheName() {
        let match = SommelierViewModel.match(recommended(id: UUID().uuidString, name: "summer rose"),
                                             in: [red, rose])
        #expect(match == rose.id)
    }

    @Test func aWineThatIsNotInTheCellarMatchesNothing() {
        let match = SommelierViewModel.match(recommended(id: "not-an-id", name: "Invented Wine"),
                                             in: [red, rose])
        #expect(match == nil)
    }
}
