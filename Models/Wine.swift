import Foundation
import SwiftData

/// A wine in the user's cellar, as stored.
///
/// Persisted with SwiftData, and mirrored to iCloud when the user turns sync on. CloudKit sets the
/// shape: every attribute is optional or has a default, nothing is unique, and the relationship is
/// optional with an inverse. The defaults are placeholders; `init` sets real values.
///
/// The rules about a wine live on its value-type twin, ``WineRecord``. Read `record` to apply them
/// and `update(from:)` to store the result.
@Model
final class Wine {
    /// Stable identity, separate from SwiftData's `persistentModelID`. Not `.unique`: CloudKit
    /// forbids unique constraints.
    var uuid: UUID = UUID()

    var name: String = ""
    var producer: String?
    var vintage: Int?
    var region: String?
    var varietal: String?
    var notes: String?

    // Stored as the enums' raw tokens rather than as the enums, so a token this build doesn't
    // know, written by a newer build on another device, reads as a fallback instead of failing to
    // load the row. See `WineColor.stored(_:)`.
    var colorToken: String = WineColor.red.rawValue
    var styleToken: String = WineStyle.still.rawValue
    var sweetnessToken: String?

    var quantity: Int = 1
    var location: String?
    var price: Double?
    var drinkFrom: Int?
    var drinkUntil: Int?
    var rating: Int?

    var dateAdded: Date = Date()
    var isArchived: Bool = false
    var consumedDate: Date?

    /// The label photo. Owned by the wine: deleting the wine deletes it.
    @Relationship(deleteRule: .cascade, inverse: \WinePhoto.wine)
    var photo: WinePhoto?

    init(_ record: WineRecord) {
        uuid = record.id
        dateAdded = record.dateAdded
        update(from: record)
    }

    /// This wine as plain values.
    var record: WineRecord {
        WineRecord(
            id: uuid,
            name: name,
            producer: producer,
            vintage: vintage,
            region: region,
            varietal: varietal,
            color: WineColor.stored(colorToken),
            style: WineStyle.stored(styleToken),
            sweetness: WineSweetness.stored(sweetnessToken),
            notes: notes,
            quantity: quantity,
            location: location,
            price: price,
            drinkFrom: drinkFrom,
            drinkUntil: drinkUntil,
            rating: rating,
            dateAdded: dateAdded,
            isArchived: isArchived,
            consumedDate: consumedDate)
    }

    /// Store `record`'s values. Identity and the date added are fixed when the wine is created.
    func update(from record: WineRecord) {
        name = record.name
        producer = record.producer
        vintage = record.vintage
        region = record.region
        varietal = record.varietal
        notes = record.notes
        colorToken = record.color.rawValue
        styleToken = record.style.rawValue
        sweetnessToken = record.sweetness?.rawValue
        quantity = record.quantity
        location = record.location
        price = record.price
        drinkFrom = record.drinkFrom
        drinkUntil = record.drinkUntil
        rating = record.rating
        isArchived = record.isArchived
        consumedDate = record.consumedDate
    }

    /// Change the wine through one of ``WineRecord``'s rules: `wine.change { $0.drinkBottle() }`.
    func change(_ edit: (inout WineRecord) -> Void) {
        var edited = record
        edit(&edited)
        update(from: edited)
    }
}

/// A wine's label photo.
///
/// Stored resized and compressed (see ``ImageProcessing``), never at the camera's full resolution.
/// The large `imageData` is kept in external storage, so it stays out of the main store file and
/// syncs as a CloudKit asset. The small `thumbnailData` is kept inline for cheap list rows.
///
/// A photo is never edited in place. Replacing a wine's photo creates a new `WinePhoto` with a new
/// `uuid`, which is what lets ``ThumbnailCache`` key decoded thumbnails by it.
@Model
final class WinePhoto {
    var uuid: UUID = UUID()

    @Attribute(.externalStorage) var imageData: Data = Data()

    /// A small JPEG for list rows. Anything that draws the photo large uses `imageData`.
    var thumbnailData: Data = Data()

    var addedAt: Date = Date()

    /// Inverse of `Wine.photo`.
    var wine: Wine?

    init(imageData: Data, thumbnailData: Data) {
        self.imageData = imageData
        self.thumbnailData = thumbnailData
    }
}
