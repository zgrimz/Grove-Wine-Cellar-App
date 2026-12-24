import Foundation

/// Anthropic's Messages API, using structured outputs (`output_config.format`) so the answer
/// arrives as JSON that matches the schema.
///
/// Not a forced tool call: Anthropic's newest models reject `tool_choice` values that force a tool
/// (a 400), and the model is whichever one the user picked from the provider's own list. Structured
/// outputs are accepted by every model that list can return. For the same reason this sends no
/// `thinking`, effort or sampling parameters, which only some models accept.
struct AnthropicWire: AIWireFormat {
    private let base = "https://api.anthropic.com/v1"

    func endpoint() -> URL {
        // Constant string, so the force-unwrap can't fail: no user text goes into this URL.
        URL(string: "\(base)/messages")!
    }

    func headers(apiKey: String) -> [String: String] {
        ["Content-Type": "application/json",
         "x-api-key": apiKey,
         "anthropic-version": "2023-06-01"]
    }

    func requestBody(for request: AIStructuredRequest) -> [String: Any] {
        var content: [[String: Any]] = []
        // Image before text, as the label scanner frames it.
        if let image = request.image {
            content.append(["type": "image",
                            "source": ["type": "base64",
                                       "media_type": image.mediaType,
                                       "data": image.base64]])
        }
        content.append(["type": "text", "text": request.userText])

        return [
            "model": request.modelID,
            "max_tokens": scaledMaxTokens(request.maxTokens),
            "system": request.systemPrompt,
            "messages": [["role": "user", "content": content]],
            "output_config": ["format": ["type": "json_schema",
                                         "schema": Self.sealed(plainSchema(for: request.schema))]],
        ]
    }

    /// Structured outputs require `additionalProperties: false` on every object in the schema.
    /// Added here, so the schemas the features write stay vendor-neutral.
    static func sealed(_ schema: [String: Any]) -> [String: Any] {
        var sealed = schema
        if allowsObject(schema["type"]) { sealed["additionalProperties"] = false }
        if let properties = schema["properties"] as? [String: Any] {
            sealed["properties"] = properties.mapValues { value -> Any in
                (value as? [String: Any]).map(Self.sealed) ?? value
            }
        }
        if let items = schema["items"] as? [String: Any] { sealed["items"] = Self.sealed(items) }
        for key in ["anyOf", "allOf"] {
            if let options = schema[key] as? [[String: Any]] { sealed[key] = options.map(Self.sealed) }
        }
        return sealed
    }

    private static func allowsObject(_ type: Any?) -> Bool {
        if let name = type as? String { return name == "object" }
        if let names = type as? [String] { return names.contains("object") }
        return false
    }

    /// The JSON is the **last** `text` block. Current models think before they answer, so the first
    /// block is often a `thinking` block with no text at all.
    func structuredOutput(from root: [String: Any]) throws -> [String: Any] {
        // Anything but a normal finish (`max_tokens`, `refusal`, `schema_enforcement_failed`) can
        // leave JSON that is cut short or doesn't match the schema.
        if let stopReason = root["stop_reason"] as? String, stopReason != "end_turn" {
            throw AIClient.CallError.noStructuredOutput
        }
        guard let content = root["content"] as? [[String: Any]],
              let text = content.last(where: { $0["type"] as? String == "text" })?["text"] as? String,
              let object = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
        else { throw AIClient.CallError.noStructuredOutput }
        return object
    }

    func isRefusal(_ root: [String: Any]) -> Bool {
        (root["stop_reason"] as? String) == "refusal"
    }

    func isTruncated(_ root: [String: Any]) -> Bool {
        (root["stop_reason"] as? String) == "max_tokens"
    }

    /// Thinking is billed against `max_tokens` on current models, and several of them always think.
    /// A budget sized for the answer alone can be spent before the answer starts, so every request
    /// gets at least this much. Only tokens actually generated are charged.
    func scaledMaxTokens(_ base: Int) -> Int { max(base, 16_000) }

    /// Thinking also takes time, and nothing arrives until the whole response is ready.
    func scaledTimeout(_ base: TimeInterval) -> TimeInterval { base * 1.5 }

    // MARK: Models

    func modelsEndpoint() -> URL {
        // Constant string, so the force-unwrap can't fail: no user text goes into this URL.
        URL(string: "\(base)/models?limit=100")!
    }

    /// Every model this endpoint returns is a Messages-API model, so no filtering is needed, and
    /// `display_name` gives a properly formatted label.
    func parseModels(from root: [String: Any]) -> [AIModelInfo] {
        ((root["data"] as? [[String: Any]]) ?? []).compactMap { item in
            guard let id = item["id"] as? String else { return nil }
            return AIModelInfo(id: id, displayName: (item["display_name"] as? String) ?? id)
        }
    }
}
