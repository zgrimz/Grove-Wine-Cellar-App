import Foundation
import SwiftData
import Testing
import UIKit
@testable import GroveWineCellar

/// The SwiftData store, exercised against an in-memory container.
@MainActor
struct CellarStoreTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try CellarStore.inMemory()
    }

    private let full = WineRecord(name: "Hillside Red", producer: "Example Estate", vintage: 2018,
                                  region: "Rioja", varietal: "Tempranillo", color: .rose, style: .sparkling,
                                  sweetness: .offDry, notes: "Decant", quantity: 3, location: "Rack B",
                                  price: 24.5, drinkFrom: 2024, drinkUntil: 2030, rating: 4,
                                  dateAdded: Date(timeIntervalSince1970: 1_700_000_000))

    private func fetchWines() throws -> [Wine] {
        try context.fetch(FetchDescriptor<Wine>())
    }

    // MARK: Records in and out

    @Test func aWineKeepsEveryFieldThroughTheStore() throws {
        context.insert(Wine(full))
        try context.save()

        let stored = try #require(try fetchWines().first)
        #expect(stored.record == full)
    }

    @Test func aSparseWineKeepsItsBlanks() throws {
        let sparse = WineRecord(name: "Just a Name")
        context.insert(Wine(sparse))
        try context.save()

        let stored = try #require(try fetchWines().first)
        #expect(stored.record == sparse)
    }

    @Test func changingAWineThroughItsRecordIsStored() throws {
        let wine = Wine(WineRecord(name: "Last Bottle", quantity: 1))
        context.insert(wine)
        wine.change { $0.drinkBottle() }
        try context.save()

        let stored = try #require(try fetchWines().first)
        #expect(stored.quantity == 0)
        #expect(stored.isArchived)
        #expect(stored.consumedDate != nil)
    }

    @Test func anUnknownStoredTokenReadsAsAFallback() throws {
        let wine = Wine(full)
        wine.colorToken = "a-colour-from-a-newer-build"
        wine.styleToken = "a-style-from-a-newer-build"
        wine.sweetnessToken = "a-sweetness-from-a-newer-build"
        context.insert(wine)
        try context.save()

        let record = try #require(try fetchWines().first).record
        #expect(record.color == .other)
        #expect(record.style == .still)
        #expect(record.sweetness == nil)
    }

    // MARK: Photos

    @Test func deletingAWineDeletesItsPhoto() throws {
        let wine = Wine(full)
        let photo = WinePhoto(imageData: Data([1, 2, 3]), thumbnailData: Data([4]))
        context.insert(wine)
        context.insert(photo)
        wine.photo = photo
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<WinePhoto>()) == 1)

        context.delete(wine)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Wine>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WinePhoto>()) == 0)
    }

    // MARK: The form

    private func sampleImage(width: CGFloat = 3000, height: CGFloat = 4000) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.systemRed.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// AI switched off, so attaching a photo never reaches the network.
    private func settingsWithAIOff() -> AISettings {
        let suite = "CellarStoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return AISettings(defaults: defaults)
    }

    @Test func savingANewWineStoresItWithItsPhoto() async throws {
        let model = WineFormModel(wine: nil, settings: settingsWithAIOff())
        model.draft.name = "  Hillside Red  "
        model.draft.vintage = "2018"
        model.draft.quantity = 6
        try await model.attachPhoto(sampleImage())
        #expect(model.hasChanges)

        try model.save(in: context)

        let stored = try #require(try fetchWines().first)
        #expect(stored.name == "Hillside Red")
        #expect(stored.vintage == 2018)
        #expect(stored.quantity == 6)
        let photo = try #require(stored.photo)
        #expect(!photo.imageData.isEmpty)
        #expect(!photo.thumbnailData.isEmpty)
        #expect(photo.thumbnailData.count < photo.imageData.count)
    }

    @Test func aDraftThatFailsValidationStoresNothing() throws {
        let model = WineFormModel(wine: nil, settings: settingsWithAIOff())
        model.draft.name = "Wine"
        model.draft.vintage = "20199"

        #expect(throws: WineYear.ParseError.self) { try model.save(in: context) }
        #expect(try fetchWines().isEmpty)
    }

    @Test func editingAWineUpdatesItInPlace() throws {
        let wine = Wine(full)
        context.insert(wine)
        try context.save()

        let model = WineFormModel(wine: wine, settings: settingsWithAIOff())
        #expect(!model.hasChanges)
        model.draft.name = "Renamed"
        model.draft.rating = 5
        #expect(model.hasChanges)
        try model.save(in: context)

        let stored = try fetchWines()
        #expect(stored.count == 1)
        #expect(stored.first?.name == "Renamed")
        #expect(stored.first?.rating == 5)
        #expect(stored.first?.uuid == full.id)
        #expect(stored.first?.dateAdded == full.dateAdded)
    }

    @Test func replacingAPhotoLeavesExactlyOne() async throws {
        let wine = Wine(full)
        let original = WinePhoto(imageData: Data([1, 2, 3]), thumbnailData: Data([4]))
        context.insert(wine)
        context.insert(original)
        wine.photo = original
        try context.save()
        let originalID = original.uuid

        let model = WineFormModel(wine: wine, settings: settingsWithAIOff())
        try await model.attachPhoto(sampleImage(width: 800, height: 600))
        try model.save(in: context)

        #expect(try context.fetchCount(FetchDescriptor<WinePhoto>()) == 1)
        let stored = try #require(try fetchWines().first?.photo)
        #expect(stored.uuid != originalID, "a new photo is a new object, so cached thumbnails can't go stale")
    }

    @Test func removingAPhotoDeletesIt() throws {
        let wine = Wine(full)
        let photo = WinePhoto(imageData: Data([1, 2, 3]), thumbnailData: Data([4]))
        context.insert(wine)
        context.insert(photo)
        wine.photo = photo
        try context.save()

        let model = WineFormModel(wine: wine, settings: settingsWithAIOff())
        model.removePhoto()
        #expect(model.hasChanges)
        try model.save(in: context)

        #expect(try fetchWines().first?.photo == nil)
        #expect(try context.fetchCount(FetchDescriptor<WinePhoto>()) == 0)
    }

    // MARK: Photo sizes

    @Test func aLargePhotoIsShrunkToTheStoredSize() throws {
        let processed = try #require(ImageProcessing.process(sampleImage(width: 3000, height: 4000)))
        let full = try #require(UIImage(data: processed.full))
        let thumbnail = try #require(UIImage(data: processed.thumbnail))

        #expect(full.size.height * full.scale == ImageProcessing.fullLongEdge)
        #expect(full.size.width * full.scale == 1176, "aspect ratio kept")
        #expect(thumbnail.size.height * thumbnail.scale == ImageProcessing.thumbnailLongEdge)
    }

    @Test func aSmallPhotoIsNeverEnlarged() {
        let size = ImageProcessing.fittedSize(for: CGSize(width: 400, height: 300), scale: 2,
                                              longEdge: ImageProcessing.fullLongEdge)
        #expect(size == CGSize(width: 800, height: 600))
    }

    // MARK: Opening the store

    /// The configuration's default is to sync whenever the build carries the iCloud entitlement.
    /// The user's choice has to be what decides.
    @Test func syncHappensOnlyWhenAskedFor() {
        #expect(CellarStore.configuration(cloudKit: false).cloudKitContainerIdentifier == nil)
        #expect(CellarStore.configuration(cloudKit: true).cloudKitContainerIdentifier
                == CellarStore.cloudContainerIdentifier)
    }

    @Test func aCloudStoreThatCannotOpenFallsBackToLocal() throws {
        struct CloudUnavailable: Error {}
        var attempts: [Bool] = []
        let opened = try OpenedStore<String>.open(wantsCloud: true) { cloudKit in
            attempts.append(cloudKit)
            if cloudKit { throw CloudUnavailable() }
            return "local store"
        }
        #expect(attempts == [true, false])
        #expect(opened.store == "local store")
        guard case .fellBack = opened.state else {
            Issue.record("expected a fallback, got \(opened.state)")
            return
        }
        #expect(!opened.state.isCloudKit)
    }

    @Test func theStoreOpensAsAsked() throws {
        let local = try OpenedStore<String>.open(wantsCloud: false) { $0 ? "cloud" : "local" }
        #expect(local.store == "local")
        #expect(local.state == .local)

        let cloud = try OpenedStore<String>.open(wantsCloud: true) { $0 ? "cloud" : "local" }
        #expect(cloud.store == "cloud")
        #expect(cloud.state == .cloudKit)
    }

    @Test func noStoreAtAllIsAnError() {
        struct Broken: Error {}
        #expect(throws: Broken.self) {
            try OpenedStore<String>.open(wantsCloud: true) { _ in throw Broken() }
        }
    }
}
