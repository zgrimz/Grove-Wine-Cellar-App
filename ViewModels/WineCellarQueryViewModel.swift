import Foundation
import SwiftUI

@MainActor
class WineCellarQueryViewModel: ObservableObject {
    @Published var foodInput = ""
    @Published var currentRecommendation: WineRecommendation?
    /// What the user asked for, kept so the result can say what it answers.
    @Published var answeredQuery: String?
    @Published var matchedWine: Wine?
    /// Why the last request produced no recommendation. Shown above the input, which keeps its text.
    @Published var errorMessage: String?
    @Published var isLoading = false
    @Published var pairingType: PairingType = .food
    @Published var selectedWineColor: WineColor?

    private let repository: WineRepository
    private let settings: AISettings

    init(repository: WineRepository, settings: AISettings = .shared) {
        self.repository = repository
        self.settings = settings
    }

    private var trimmedInput: String {
        foodInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canAsk: Bool { !trimmedInput.isEmpty && !isLoading }

    func getPairing() async {
        let query = trimmedInput
        guard !query.isEmpty, !isLoading else { return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let credentials = try settings.credentials(for: .pairing)
            let inventory = try repository.fetchWines()
            let recommendation = try await SommelierService.recommend(
                query: query, inventory: inventory, pairingType: pairingType,
                preferredColor: selectedWineColor, credentials: credentials)

            matchedWine = Self.match(recommendation.recommendedWine, in: inventory)
            currentRecommendation = recommendation
            answeredQuery = query
            foodInput = ""
        } catch {
            AppLog.error(.ai, "Pairing request failed", error)
            errorMessage = error.localizedDescription
        }
    }

    /// The cellar's wine for a recommendation: by id, which the model copies from the inventory,
    /// or failing that by an exact name.
    static func match(_ recommended: WineRecommendation.RecommendedWine, in inventory: [Wine]) -> Wine? {
        if let id = UUID(uuidString: recommended.id), let wine = inventory.first(where: { $0.id == id }) {
            return wine
        }
        return inventory.first { $0.name.compare(recommended.name, options: .caseInsensitive) == .orderedSame }
    }

    func reset() {
        currentRecommendation = nil
        answeredQuery = nil
        matchedWine = nil
        errorMessage = nil
        foodInput = ""
        pairingType = .food
        selectedWineColor = nil
    }

    /// Save a change made to the recommended wine from its detail screen. One marked for deletion
    /// is deleted instead, and the recommendation stops linking to it.
    func updateWine(_ wine: Wine) async {
        do {
            try repository.saveWine(wine)
            matchedWine = wine.markedForDeletion ? nil : wine
        } catch {
            AppLog.error(.data, "Couldn't save a change to the recommended wine", error)
            errorMessage = "Your changes to \(wine.name) couldn't be saved. \(error.localizedDescription)"
        }
    }
}
