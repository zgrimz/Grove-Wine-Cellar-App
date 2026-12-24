import SwiftUI
import UIKit
import Foundation

@MainActor
class WineFormViewModel: ObservableObject {
    @Published var name = ""
    @Published var color = WineColor.red
    @Published var style = WineStyle.still
    @Published var sweetness: Set<WineSweetness> = []
    @Published var producer = ""
    @Published var vintage = ""
    @Published var region = ""
    @Published var varietal = ""
    @Published var notes = ""
    @Published var image: UIImage? {
        didSet {
            // Any change to image is considered a modification
            imageWasModified = true
        }
    }
    @Published var isProcessing = false
    @Published var showingImagePicker = false
    @Published var showingCamera = false

    var isEditMode: Bool { wine != nil }
    private var imageWasModified = false

    private let onSave: (Wine) async -> Void
    private let wine: Wine?
    private let settings: AISettings

    init(onSave: @escaping (Wine) async -> Void, wine: Wine? = nil, settings: AISettings = .shared) {
        self.onSave = onSave
        self.wine = wine
        self.settings = settings

        if let wine = wine {
            self.name = wine.name
            self.color = wine.color
            self.style = wine.style
            self.sweetness = wine.sweetness
            self.producer = wine.producer ?? ""
            self.vintage = wine.vintage?.description ?? ""
            self.region = wine.region ?? ""
            self.varietal = wine.varietal ?? ""
            self.notes = wine.notes ?? ""

            if let imagePath = wine.imagePath {
                self.image = ImageStorageService.shared.loadImage(fromPath: imagePath)
            }

            // Reset flag after loading existing data - loading isn't a modification
            self.imageWasModified = false
        }
    }

    /// A name is the one thing a wine must have.
    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isProcessing
    }

    /// Whether a new photo will be read by the AI provider. False until AI is switched on in
    /// Settings with a key and a model, and a photo is then simply attached.
    var canScanLabels: Bool { settings.canScanLabels }

    /// Read the label in `image` and fill in the form from it.
    ///
    /// Call this only for a photo the user has just taken or chosen. A new wine takes everything
    /// the label gave. A wine being edited keeps what it already has and takes only what is blank,
    /// so swapping a photo never replaces details the user entered.
    func scanLabel(in image: UIImage) async throws {
        guard settings.canScanLabels else { return }
        let credentials = try settings.credentials(for: .labelScanning)
        guard let jpeg = ImageProcessing.uploadJPEG(from: image) else {
            throw LabelScanError.imageUnreadable
        }

        isProcessing = true
        defer { isProcessing = false }

        let attributes = try await VisionService.recognizeWineLabel(jpegData: jpeg, credentials: credentials)
        apply(attributes)
    }

    private func apply(_ attributes: RecognizedWineAttributes) {
        if isEditMode {
            if producer.isEmpty { producer = attributes.producer ?? "" }
            if vintage.isEmpty { vintage = attributes.vintage.map(String.init) ?? "" }
            if region.isEmpty { region = attributes.region ?? "" }
            if varietal.isEmpty { varietal = attributes.varietal ?? "" }
            if sweetness.isEmpty { sweetness = attributes.sweetness ?? [] }
        } else {
            name = attributes.name
            color = attributes.color
            style = attributes.style
            sweetness = attributes.sweetness ?? []
            producer = attributes.producer ?? ""
            vintage = attributes.vintage.map(String.init) ?? ""
            region = attributes.region ?? ""
            varietal = attributes.varietal ?? ""
        }
    }

    func save() async throws {
        // Validated before anything is written, so a bad vintage can't cost the wine its photo.
        let vintageYear = try Wine.parseVintage(vintage)

        var imagePath = wine?.imagePath

        // Only update image storage if the image was actually modified
        if imageWasModified {
            // Save the new image first, so a failure leaves the old one in place.
            let newPath = try image.map { try ImageStorageService.shared.saveImage($0, withName: "wine") }
            if let oldPath = imagePath {
                try? ImageStorageService.shared.deleteImage(atPath: oldPath)
            }
            imagePath = newPath
        }

        let wine = Wine(
            id: self.wine?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            color: color,
            style: style,
            sweetness: sweetness,
            producer: Self.nilIfBlank(producer),
            vintage: vintageYear,
            region: Self.nilIfBlank(region),
            varietal: Self.nilIfBlank(varietal),
            notes: Self.nilIfBlank(notes),
            imagePath: imagePath,
            dateAdded: self.wine?.dateAdded ?? Date(),
            isArchived: self.wine?.isArchived ?? false
        )

        await onSave(wine)
    }

    private static func nilIfBlank(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
