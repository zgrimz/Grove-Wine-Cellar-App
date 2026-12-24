import Foundation

/// One model offered by a provider, as shown in the Settings picker.
struct AIModelInfo: Codable, Identifiable, Hashable {
    var id: String
    var displayName: String
}

/// Translates this app's vendor-neutral ``AIStructuredRequest`` into one provider's wire format,
/// and reads that provider's response back out again.
protocol AIWireFormat {
    /// Where to POST a request.
    func endpoint() -> URL
    func headers(apiKey: String) -> [String: String]
    func requestBody(for request: AIStructuredRequest) -> [String: Any]

    /// Pull the JSON object the request asked for out of a decoded response body.
    func structuredOutput(from root: [String: Any]) throws -> [String: Any]

    /// True when the model declined on safety or policy grounds.
    func isRefusal(_ root: [String: Any]) -> Bool
    /// True when the response hit its output ceiling before finishing the answer.
    func isTruncated(_ root: [String: Any]) -> Bool
    /// True when this status and body mean "your API key is wrong". The default treats 401 and 403
    /// as a rejected key; a provider that signals it differently overrides this.
    func isAuthFailure(status: Int, root: [String: Any]?) -> Bool

    /// Turn the answer-sized output budget into this provider's accounting.
    func scaledMaxTokens(_ base: Int) -> Int
    /// Scale the timeout likewise.
    func scaledTimeout(_ base: TimeInterval) -> TimeInterval

    func modelsEndpoint() -> URL
    func parseModels(from root: [String: Any]) -> [AIModelInfo]
}

extension AIWireFormat {
    func scaledMaxTokens(_ base: Int) -> Int { base }
    func scaledTimeout(_ base: TimeInterval) -> TimeInterval { base }
    func isAuthFailure(status: Int, root: [String: Any]?) -> Bool { status == 401 || status == 403 }

    /// The requested object in plain JSON Schema. `required` is omitted when empty rather than
    /// sent as `[]`, so every provider sees one shape.
    func plainSchema(for schema: AISchema) -> [String: Any] {
        var object: [String: Any] = ["type": "object", "properties": schema.properties]
        if !schema.required.isEmpty { object["required"] = schema.required }
        return object
    }
}

/// Both providers report failures as `{"error": {"message": …}}`, so this is shared rather than a
/// per-provider requirement.
func aiErrorMessage(from data: Data, root: [String: Any]?) -> String {
    if let error = root?["error"] as? [String: Any], let message = error["message"] as? String {
        return message
    }
    return String(data: data, encoding: .utf8)?.prefix(200).description ?? "Unknown error"
}
