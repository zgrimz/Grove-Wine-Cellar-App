import Foundation

/// One image attached to an AI request. Always JPEG in this app: ``ImageProcessing`` re-encodes
/// every photo before upload, so `mediaType` is a fact rather than a guess.
struct AIImage {
    var base64: String
    var mediaType: String
}

/// The JSON object an ``AIStructuredRequest`` asks the model to return.
struct AISchema {
    /// A short identifier. OpenAI uses it as the function name.
    var name: String
    var description: String
    /// JSON Schema `properties` for the object, in plain vendor-neutral form. Give a field that
    /// can be missing a type that allows `null`, and list it in `required` anyway: that is the one
    /// shape both providers accept. Don't use provider extensions such as `nullable`.
    var properties: [String: Any]
    /// Property names the model must supply.
    var required: [String]
}

/// A vendor-neutral description of the only AI interaction this app performs: one single-turn
/// request that must come back as a JSON object matching `schema`.
///
/// Both features are shaped this way (one system prompt, one user message, optionally one image,
/// no history), so this covers them without a general conversation type.
struct AIStructuredRequest {
    var modelID: String
    /// Output budget for the answer itself. Providers that spend the same allowance on reasoning
    /// raise it. See `AIWireFormat.scaledMaxTokens(_:)`.
    var maxTokens: Int
    var systemPrompt: String
    var userText: String
    var image: AIImage?
    var schema: AISchema
    /// Request timeout, likewise scaled per provider by `AIWireFormat.scaledTimeout(_:)`.
    var timeout: TimeInterval
}
