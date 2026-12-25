import Foundation
import Testing
@testable import GroveWineCellar

struct VisionServiceTests {
    @Test func readsACompleteLabel() throws {
        let attributes = try VisionService.attributes(from: [
            "name": "Les Clos", "producer": "Domaine Example", "vintage": 2019,
            "region": "Chablis Grand Cru", "varietal": "Chardonnay",
            "color": "White", "style": "Still", "sweetness": "Dry",
        ])
        #expect(attributes.name == "Les Clos")
        #expect(attributes.producer == "Domaine Example")
        #expect(attributes.vintage == 2019)
        #expect(attributes.region == "Chablis Grand Cru")
        #expect(attributes.varietal == "Chardonnay")
        #expect(attributes.color == .white)
        #expect(attributes.style == .still)
        #expect(attributes.sweetness == .dry)
    }

    @Test func matchesTheStoredTokensToo() throws {
        let attributes = try VisionService.attributes(from: [
            "name": "Token Wine", "color": "rose", "style": "fortified", "sweetness": "off_dry",
        ])
        #expect(attributes.color == .rose)
        #expect(attributes.style == .fortified)
        #expect(attributes.sweetness == .offDry)
    }

    @Test func matchesEnumValuesWithoutAccentsOrCase() throws {
        let attributes = try VisionService.attributes(from: [
            "name": "Summer Pink", "color": "Rosé", "style": "SPARKLING", "sweetness": "off dry",
        ])
        #expect(attributes.color == .rose)
        #expect(attributes.style == .sparkling)
        #expect(attributes.sweetness == .offDry)
    }

    @Test func anUnknownValueCostsOnlyThatField() throws {
        let attributes = try VisionService.attributes(from: [
            "name": "Odd One", "color": "Purple", "style": "Frozen", "sweetness": "Syrupy",
            "producer": NSNull(), "region": "  ", "varietal": "null",
        ])
        #expect(attributes.name == "Odd One")
        #expect(attributes.color == .other)
        #expect(attributes.style == .still)
        #expect(attributes.sweetness == nil)
        #expect(attributes.producer == nil)
        #expect(attributes.region == nil)
        #expect(attributes.varietal == nil)
    }

    @Test func acceptsAVintageSentAsText() throws {
        let attributes = try VisionService.attributes(from: ["name": "Wine", "vintage": "2015"])
        #expect(attributes.vintage == 2015)
    }

    @Test(arguments: [0, 19, 20199, -2019])
    func dropsAnImplausibleVintage(year: Int) throws {
        let attributes = try VisionService.attributes(from: ["name": "Wine", "vintage": year])
        #expect(attributes.vintage == nil)
    }

    @Test func aPhotoWithNoWineIsAnError() {
        #expect(throws: LabelScanError.noWineFound) {
            try VisionService.attributes(from: ["name": NSNull(), "color": "Other", "style": "Still"])
        }
        #expect(throws: LabelScanError.noWineFound) {
            try VisionService.attributes(from: ["name": "   "])
        }
    }

    @Test func theSchemaOffersExactlyTheStoredValues() throws {
        let properties = VisionService.schema.properties
        let color = try #require(properties["color"] as? [String: Any])
        #expect(color["enum"] as? [String] == WineColor.allCases.map(\.rawValue))
        #expect(Set(VisionService.schema.required) == Set(properties.keys),
                "every field is required and nullable, the one shape both providers accept")
    }

    @Test func theRequestCarriesTheImage() {
        let request = VisionService.request(base64Image: "QUJD", modelID: "some-model", timeout: 30)
        #expect(request.image?.base64 == "QUJD")
        #expect(request.image?.mediaType == "image/jpeg")
        #expect(request.modelID == "some-model")
    }
}
