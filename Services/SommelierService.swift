import Foundation

enum PairingType {
    case food
    case occasion
}

/// The sommelier's answer.
struct WineRecommendation: Codable, Equatable {
    struct RecommendedWine: Codable, Equatable {
        let name: String
        let producer: String?
        /// A string, to carry "NV" as well as a year.
        let vintage: String?
        /// The cellar's id for the wine, as given to the model in the inventory.
        let id: String
    }

    struct BetterPairing: Codable, Equatable {
        let wine: String
        let explanation: String
    }

    let recommendedWine: RecommendedWine
    let whyThisPair: [String]
    /// 1 to 10.
    let pairingConfidence: Int
    /// A wine the user doesn't own that would suit better. Present only when confidence is low.
    let betterPairingRecommendation: BetterPairing?

    /// The wine's name with its vintage, for display.
    var recommendation: String {
        if let vintage = recommendedWine.vintage, !vintage.isEmpty {
            return "\(recommendedWine.name) \(vintage)"
        }
        return recommendedWine.name
    }
}

/// Errors specific to pairing. Failures of the request itself are ``AIRequestError``.
enum SommelierError: LocalizedError, Equatable {
    case emptyCellar
    case noWinesOfColor(WineColor)

    var errorDescription: String? {
        switch self {
        case .emptyCellar:
            return "Your cellar is empty. Add some wines and the sommelier can pick from them."
        case .noWinesOfColor(let color):
            return "You have no \(color.displayName.lowercased()) wines in your cellar. Choose another wine type, or Any."
        }
    }
}

/// Picks a wine from the user's cellar for a dish or an occasion, using whichever AI provider the
/// user selected.
enum SommelierService {
    static func recommend(query: String, inventory: [WineRecord], pairingType: PairingType = .food,
                          preferredColor: WineColor? = nil, credentials: AISettings.Credentials,
                          timeout: TimeInterval = 60) async throws -> WineRecommendation {
        // Checked before anything is sent: a model asked to choose from nothing invents a wine.
        let candidates = try candidates(from: inventory, preferredColor: preferredColor)

        let output: [String: Any]
        do {
            output = try await AIClient.structuredOutput(
                request(query: query, candidates: candidates, pairingType: pairingType,
                        modelID: credentials.modelID, timeout: timeout),
                provider: credentials.provider, apiKey: credentials.apiKey)
        } catch let error as AIClient.CallError {
            throw AIRequestError(error, provider: credentials.provider)
        }
        return try recommendation(from: output)
    }

    /// The wines the model may choose from: in the cellar with a bottle left, and of the preferred
    /// colour if one is set.
    static func candidates(from inventory: [WineRecord], preferredColor: WineColor?) throws -> [WineRecord] {
        let current = inventory.filter { !$0.isArchived && $0.quantity > 0 }
        guard !current.isEmpty else { throw SommelierError.emptyCellar }
        guard let preferredColor else { return current }
        let matching = current.filter { $0.color == preferredColor }
        guard !matching.isEmpty else { throw SommelierError.noWinesOfColor(preferredColor) }
        return matching
    }

    // MARK: Request construction

    static func request(query: String, candidates: [WineRecord], pairingType: PairingType,
                        modelID: String, timeout: TimeInterval) -> AIStructuredRequest {
        let ask = pairingType == .food
            ? "Please recommend a wine to pair with this dish:"
            : "Please recommend a wine for this occasion:"
        return AIStructuredRequest(
            modelID: modelID,
            maxTokens: 1024,
            systemPrompt: systemPrompt(for: pairingType),
            userText: """
            Available Wine Inventory:
            \(formatInventory(candidates))

            \(ask)
            \(query)
            """,
            image: nil,
            schema: schema,
            timeout: timeout)
    }

    private static func systemPrompt(for pairingType: PairingType) -> String {
        let subject = pairingType == .food ? "dish or meal" : "occasion"
        return """
        You are a professional sommelier. Given a wine inventory and a \(subject), recommend the \
        single best wine from that inventory.

        Rules:
        - Where two wines suit equally, prefer one inside its drinking window over one that is \
        too young or past it. The current year is \(WineYear.currentYear).
        - Choose only from the inventory. Copy the chosen wine's ID exactly into id, and its name, \
        producer and vintage as the inventory gives them. Use null for a producer or vintage the \
        inventory doesn't list.
        - whyThisPair is two to four short reasons, each tied to the wine's own character \
        (acidity, tannin, body, flavour) and how it meets the \(subject).
        - pairingConfidence is a whole number from 1 to 10 for how well this wine suits the \
        \(subject). Be honest when the inventory has nothing ideal.
        - Set betterPairingRecommendation only when pairingConfidence is below 8: a wine style or \
        variety not in the inventory that would suit better, and why. Otherwise null.
        """
    }

    static let schema = AISchema(
        name: "recommend_wine",
        description: "Record the wine chosen from the inventory and why.",
        properties: [
            "recommendedWine": [
                "type": "object",
                "properties": [
                    "id": ["type": "string", "description": "The ID value from the inventory."],
                    "name": ["type": "string"],
                    "producer": ["type": ["string", "null"]],
                    "vintage": ["type": ["string", "null"], "description": "The year, or NV."],
                ] as [String: Any],
                "required": ["id", "name", "producer", "vintage"],
            ] as [String: Any],
            "whyThisPair": ["type": "array", "items": ["type": "string"]] as [String: Any],
            "pairingConfidence": ["type": "integer", "description": "1 to 10."],
            "betterPairingRecommendation": [
                "anyOf": [
                    [
                        "type": "object",
                        "properties": [
                            "wine": ["type": "string"],
                            "explanation": ["type": "string"],
                        ],
                        "required": ["wine", "explanation"],
                    ] as [String: Any],
                    ["type": "null"],
                ],
            ],
        ],
        required: ["recommendedWine", "whyThisPair", "pairingConfidence", "betterPairingRecommendation"])

    static func formatInventory(_ inventory: [WineRecord]) -> String {
        inventory.map { wine in
            var item = "ID: \(wine.id.uuidString)\n"
            item += "Name: \(wine.name)\n"
            if let producer = wine.producer {
                item += "Producer: \(producer)\n"
            }
            if let vintage = wine.vintage {
                item += "Vintage: \(vintage)\n"
            }
            item += "Color: \(wine.color.displayName)\n"
            item += "Style: \(wine.style.displayName)\n"
            if let sweetness = wine.sweetness {
                item += "Sweetness: \(sweetness.displayName)\n"
            }
            if let region = wine.region {
                item += "Region: \(region)\n"
            }
            if let varietal = wine.varietal {
                item += "Varietal: \(varietal)\n"
            }
            if let window = wine.drinkWindowText {
                item += "Drinking window: \(window)\n"
            }
            item += "Bottles: \(wine.quantity)\n"
            if let rating = wine.rating {
                item += "Owner's rating: \(rating)/5\n"
            }
            if let notes = wine.notes, !notes.isEmpty {
                item += "Notes: \(notes)\n"
            }
            return item
        }
        .joined(separator: "\n---\n")
    }

    // MARK: Reading the answer

    static func recommendation(from output: [String: Any]) throws -> WineRecommendation {
        guard let data = try? JSONSerialization.data(withJSONObject: output),
              let decoded = try? JSONDecoder().decode(WineRecommendation.self, from: data),
              !decoded.recommendedWine.name.isEmpty else {
            throw AIRequestError.noUsableAnswer
        }
        // The schema can't bound a number, so the range is enforced here.
        return WineRecommendation(
            recommendedWine: decoded.recommendedWine,
            whyThisPair: decoded.whyThisPair.filter { !$0.isEmpty },
            pairingConfidence: min(max(decoded.pairingConfidence, 1), 10),
            betterPairingRecommendation: decoded.betterPairingRecommendation)
    }
}
