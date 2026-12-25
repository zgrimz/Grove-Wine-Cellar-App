import Foundation
import Observation
import SwiftData
import UIKit

/// The add/edit form's state: the draft, the photo, and the label scan.
@MainActor
@Observable
final class WineFormModel {
    var draft: WineDraft

    /// The photo the form is showing: the wine's own, a newly picked one, or none.
    private(set) var displayedImage: UIImage?
    private(set) var isScanning = false

    /// The wine being edited, or nil when adding one.
    @ObservationIgnored private let wine: Wine?
    @ObservationIgnored private let originalDraft: WineDraft
    @ObservationIgnored private let settings: AISettings

    private var photoChange: PhotoChange = .unchanged

    private enum PhotoChange {
        case unchanged
        case replaced(ImageProcessing.Processed)
        case removed
    }

    init(wine: Wine?, settings: AISettings = .shared) {
        self.wine = wine
        self.settings = settings
        let draft = wine.map { WineDraft($0.record) } ?? WineDraft()
        self.draft = draft
        originalDraft = draft
        displayedImage = wine?.photo.flatMap { UIImage(data: $0.imageData) }
    }

    var isEditing: Bool { wine != nil }

    var canSave: Bool { draft.hasName && !isScanning }

    /// True once there is something to lose by closing the form.
    var hasChanges: Bool {
        if case .unchanged = photoChange { return draft != originalDraft }
        return true
    }

    /// Whether a new photo will be read by the AI provider. False until AI is switched on in
    /// Settings with a key and a model, and a photo is then simply attached.
    var canScanLabels: Bool { settings.canScanLabels }

    // MARK: Photo

    /// Attach a photo the user just took or chose, and read its label when AI is set up.
    ///
    /// The photo is attached whatever happens to the scan. A scan failure is thrown so the form
    /// can say why the details weren't filled in.
    func attachPhoto(_ image: UIImage) async throws {
        guard let processed = ImageProcessing.process(image) else {
            throw LabelScanError.imageUnreadable
        }
        photoChange = .replaced(processed)
        displayedImage = UIImage(data: processed.full) ?? image

        guard settings.canScanLabels else { return }
        let credentials = try settings.credentials(for: .labelScanning)

        isScanning = true
        defer { isScanning = false }
        let attributes = try await VisionService.recognizeWineLabel(jpegData: processed.full,
                                                                    credentials: credentials)
        draft.apply(attributes, onlyBlanks: isEditing)
    }

    func removePhoto() {
        displayedImage = nil
        // A wine with no stored photo has nothing to remove.
        photoChange = wine?.photo == nil ? .unchanged : .removed
    }

    // MARK: Saving

    /// Check the draft and store it. Throws what is wrong with the draft, or the store's error.
    func save(in context: ModelContext) throws {
        let record = try draft.validated(onto: wine?.record)

        let saved: Wine
        if let wine {
            wine.update(from: record)
            saved = wine
        } else {
            saved = Wine(record)
            context.insert(saved)
        }

        switch photoChange {
        case .unchanged:
            break
        case .replaced(let processed):
            // A new object, never an edit in place: thumbnails are cached by the photo's uuid.
            if let old = saved.photo { context.delete(old) }
            let photo = WinePhoto(imageData: processed.full, thumbnailData: processed.thumbnail)
            context.insert(photo)
            saved.photo = photo
        case .removed:
            if let old = saved.photo { context.delete(old) }
            saved.photo = nil
        }

        do {
            try context.save()
        } catch {
            // Leave the wine as it was, so the form's contents are the only copy of the edit.
            context.rollback()
            throw error
        }
    }
}
