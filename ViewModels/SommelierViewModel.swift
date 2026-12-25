import Foundation
import Observation

/// The sommelier screen's state: what is being asked, and what came back.
@MainActor
@Observable
final class SommelierViewModel {
    var input = ""
    var pairingType: PairingType = .food
    var preferredColor: WineColor?

    private(set) var recommendation: WineRecommendation?
    /// What the user asked for, kept so the result can say what it answers.
    private(set) var answeredQuery: String?
    /// The cellar's id for the recommended wine, when the answer names one that is in the cellar.
    private(set) var matchedWineID: UUID?
    /// Why the last request produced no recommendation. Shown above the input, which keeps its text.
    private(set) var errorMessage: String?
    private(set) var isLoading = false

    @ObservationIgnored private let settings: AISettings

    init(settings: AISettings = .shared) {
        self.settings = settings
    }

    private var trimmedInput: String {
        input.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canAsk: Bool { !trimmedInput.isEmpty && !isLoading }

    /// Ask for a pairing from `inventory`, the cellar as it is now.
    func ask(inventory: [WineRecord]) async {
        let query = trimmedInput
        guard !query.isEmpty, !isLoading else { return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let credentials = try settings.credentials(for: .pairing)
            let answer = try await SommelierService.recommend(
                query: query, inventory: inventory, pairingType: pairingType,
                preferredColor: preferredColor, credentials: credentials)

            matchedWineID = Self.match(answer.recommendedWine, in: inventory)
            recommendation = answer
            answeredQuery = query
            input = ""
        } catch {
            AppLog.error(.ai, "Pairing request failed", error)
            errorMessage = error.localizedDescription
        }
    }

    /// The cellar's wine for a recommendation: by id, which the model copies from the inventory,
    /// or failing that by an exact name.
    nonisolated static func match(_ recommended: WineRecommendation.RecommendedWine,
                                  in inventory: [WineRecord]) -> UUID? {
        if let id = UUID(uuidString: recommended.id), inventory.contains(where: { $0.id == id }) {
            return id
        }
        return inventory.first {
            $0.name.compare(recommended.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }?.id
    }

    func reset() {
        recommendation = nil
        answeredQuery = nil
        matchedWineID = nil
        errorMessage = nil
        input = ""
    }
}
