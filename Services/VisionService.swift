import Foundation

/// Errors specific to reading a label photo. Failures of the request itself are ``AIRequestError``.
enum LabelScanError: LocalizedError, Equatable {
    case imageUnreadable
    case noWineFound

    var errorDescription: String? {
        switch self {
        case .imageUnreadable:
            return "That photo couldn't be read."
        case .noWineFound:
            return "No wine label could be read from that photo. You can fill in the details yourself."
        }
    }
}

/// Reads a wine label photo into ``RecognizedWineAttributes``, using whichever AI provider the
/// user selected.
enum VisionService {
    /// `jpegData` is the photo as it will be uploaded. See ``ImageProcessing/process(_:)``.
    static func recognizeWineLabel(jpegData: Data, credentials: AISettings.Credentials,
                                   timeout: TimeInterval = 60) async throws -> RecognizedWineAttributes {
        guard !jpegData.isEmpty else { throw LabelScanError.imageUnreadable }

        let output: [String: Any]
        do {
            output = try await AIClient.structuredOutput(
                request(base64Image: jpegData.base64EncodedString(), modelID: credentials.modelID,
                        timeout: timeout),
                provider: credentials.provider, apiKey: credentials.apiKey)
        } catch let error as AIClient.CallError {
            throw AIRequestError(error, provider: credentials.provider)
        }
        return try attributes(from: output)
    }

    // MARK: Request construction

    static func request(base64Image: String, modelID: String, timeout: TimeInterval) -> AIStructuredRequest {
        AIStructuredRequest(
            modelID: modelID,
            maxTokens: 1024,
            systemPrompt: systemPrompt,
            userText: "Read the wine label in this photo.",
            image: AIImage(base64: base64Image, mediaType: "image/jpeg"),
            schema: schema,
            timeout: timeout)
    }

    private static let systemPrompt = """
    You read photos of wine bottle labels and record what they say, for a personal cellar inventory.

    Rules:
    - name is the wine's name as a person would say it, without the producer or vintage unless \
    they are part of the name. Set name to null if the photo doesn't show a wine label.
    - Copy producer, region and vintage from the label. Use null for anything it doesn't show; \
    don't guess a vintage. A non-vintage wine has a null vintage.
    - varietal is the grape or blend. If the label doesn't print it, infer it only where the \
    appellation fixes it (Chablis is Chardonnay); otherwise null.
    - color, style and sweetness may be inferred from what the wine is. Use null for sweetness \
    when you can't tell.
    """

    static let schema = AISchema(
        name: "record_wine",
        description: "Record the details read from a wine label.",
        properties: [
            "name": ["type": ["string", "null"],
                     "description": "The wine's name. null if this isn't a wine label."],
            "producer": ["type": ["string", "null"], "description": "The winery or producer."],
            "vintage": ["type": ["integer", "null"], "description": "The four-digit vintage year."],
            "region": ["type": ["string", "null"], "description": "The region or appellation."],
            "varietal": ["type": ["string", "null"], "description": "The grape variety or blend."],
            "color": ["type": "string", "enum": WineColor.allCases.map(\.rawValue)],
            "style": ["type": "string", "enum": WineStyle.allCases.map(\.rawValue)],
            "sweetness": ["anyOf": [["type": "string", "enum": WineSweetness.allCases.map(\.rawValue)],
                                    ["type": "null"]]],
        ],
        required: ["name", "producer", "vintage", "region", "varietal", "color", "style", "sweetness"])

    // MARK: Reading the answer

    /// Lenient on purpose. One unexpected value ("Rose" for "Rosé", a vintage sent as a string)
    /// should cost that field, not the whole scan.
    static func attributes(from output: [String: Any]) throws -> RecognizedWineAttributes {
        guard let name = text(output["name"]) else { throw LabelScanError.noWineFound }
        return RecognizedWineAttributes(
            name: name,
            color: text(output["color"]).flatMap(WineColor.init(lenient:)) ?? .other,
            style: text(output["style"]).flatMap(WineStyle.init(lenient:)) ?? .still,
            sweetness: text(output["sweetness"]).flatMap(WineSweetness.init(lenient:)),
            producer: text(output["producer"]),
            vintage: vintage(output["vintage"]),
            region: text(output["region"]),
            varietal: text(output["varietal"]))
    }

    /// A non-blank string, or nil. Also drops the word "null", which models sometimes send in
    /// place of a JSON null.
    private static func text(_ value: Any?) -> String? {
        guard let string = value as? String else { return nil }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "null" else { return nil }
        return trimmed
    }

    private static func vintage(_ value: Any?) -> Int? {
        let year: Int?
        if let number = value as? NSNumber {
            year = number.intValue
        } else if let string = value as? String {
            year = Int(string.trimmingCharacters(in: .whitespaces))
        } else {
            year = nil
        }
        guard let year, WineYear.plausibleVintages.contains(year) else { return nil }
        return year
    }
}

// MARK: Lenient enum matching

private func normalized(_ value: String) -> String {
    value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        .filter { $0.isLetter }
}

/// Match a value against each case's names, ignoring case, accents and punctuation: "Rose" and
/// "rosé" are `.rose`, "off dry" is `.offDry`.
private func lenientMatch<T: CaseIterable>(_ value: String, names: (T) -> [String]) -> T? {
    let target = normalized(value)
    guard !target.isEmpty else { return nil }
    return T.allCases.first { names($0).contains { normalized($0) == target } }
}

extension WineColor {
    init?(lenient value: String) {
        guard let match: WineColor = lenientMatch(value, names: { [$0.rawValue, $0.displayName] }) else { return nil }
        self = match
    }
}

extension WineStyle {
    init?(lenient value: String) {
        guard let match: WineStyle = lenientMatch(value, names: { [$0.rawValue, $0.displayName] }) else { return nil }
        self = match
    }
}

extension WineSweetness {
    init?(lenient value: String) {
        guard let match: WineSweetness = lenientMatch(value, names: { [$0.rawValue, $0.displayName] }) else { return nil }
        self = match
    }
}
