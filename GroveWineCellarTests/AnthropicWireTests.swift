import Foundation
import Testing
@testable import GroveWineCellar

struct AnthropicWireTests {
    private let wire = AnthropicWire()

    private func request(image: AIImage? = nil) -> AIStructuredRequest {
        AIStructuredRequest(
            modelID: "some-model", maxTokens: 1024, systemPrompt: "system", userText: "user",
            image: image,
            schema: AISchema(
                name: "record", description: "Record it.",
                properties: [
                    "title": ["type": "string"],
                    "nested": ["type": "object", "properties": ["inner": ["type": "string"]]] as [String: Any],
                    "list": ["type": "array",
                             "items": ["type": "object", "properties": [:] as [String: Any]] as [String: Any]]
                        as [String: Any],
                    "maybe": ["anyOf": [["type": "object", "properties": [:] as [String: Any]] as [String: Any],
                                        ["type": "null"]]],
                ],
                required: ["title"]),
            timeout: 60)
    }

    @Test func asksForStructuredOutputAndNeverForcesATool() throws {
        let body = wire.requestBody(for: request())

        // Anthropic's newest models answer a forced tool call with a 400.
        #expect(body["tool_choice"] == nil)
        #expect(body["tools"] == nil)

        let config = try #require(body["output_config"] as? [String: Any])
        let format = try #require(config["format"] as? [String: Any])
        #expect(format["type"] as? String == "json_schema")
        let schema = try #require(format["schema"] as? [String: Any])
        #expect(schema["required"] as? [String] == ["title"])
    }

    @Test func sendsOnlyParametersEveryModelAccepts() {
        let body = wire.requestBody(for: request())
        for key in ["thinking", "temperature", "top_p", "top_k"] {
            #expect(body[key] == nil, "\(key) is rejected by some of the models a user can pick")
        }
        let config = body["output_config"] as? [String: Any]
        #expect(config?["effort"] == nil, "effort is rejected by some of the models a user can pick")
    }

    @Test func sealsEveryObjectInTheSchema() throws {
        let body = wire.requestBody(for: request())
        let config = try #require(body["output_config"] as? [String: Any])
        let format = try #require(config["format"] as? [String: Any])
        let schema = try #require(format["schema"] as? [String: Any])
        let properties = try #require(schema["properties"] as? [String: Any])

        #expect(schema["additionalProperties"] as? Bool == false)
        let nested = try #require(properties["nested"] as? [String: Any])
        #expect(nested["additionalProperties"] as? Bool == false)
        let list = try #require(properties["list"] as? [String: Any])
        let items = try #require(list["items"] as? [String: Any])
        #expect(items["additionalProperties"] as? Bool == false)
        let maybe = try #require(properties["maybe"] as? [String: Any])
        let options = try #require(maybe["anyOf"] as? [[String: Any]])
        #expect(options[0]["additionalProperties"] as? Bool == false)
        #expect(options[1]["additionalProperties"] == nil, "only objects are sealed")
        let title = try #require(properties["title"] as? [String: Any])
        #expect(title["additionalProperties"] == nil)
    }

    @Test func leavesRoomForThinking() throws {
        let body = wire.requestBody(for: request())
        let maxTokens = try #require(body["max_tokens"] as? Int)
        #expect(maxTokens >= 16_000)
    }

    @Test func putsTheImageBeforeTheText() throws {
        let body = wire.requestBody(for: request(image: AIImage(base64: "QUJD", mediaType: "image/jpeg")))
        let messages = try #require(body["messages"] as? [[String: Any]])
        let content = try #require(messages.first?["content"] as? [[String: Any]])
        #expect(content.map { $0["type"] as? String } == ["image", "text"])
    }

    @Test func readsTheLastTextBlockPastThinking() throws {
        let root: [String: Any] = [
            "stop_reason": "end_turn",
            "content": [
                ["type": "thinking", "thinking": ""],
                ["type": "text", "text": "{\"title\": \"draft\"}"],
                ["type": "text", "text": "{\"title\": \"final\"}"],
            ],
        ]
        let output = try wire.structuredOutput(from: root)
        #expect(output["title"] as? String == "final")
    }

    @Test(arguments: ["max_tokens", "refusal", "schema_enforcement_failed"])
    func rejectsAnAnswerThatDidNotFinishNormally(stopReason: String) {
        let root: [String: Any] = [
            "stop_reason": stopReason,
            "content": [["type": "text", "text": "{\"title\": \"cut short\"}"]],
        ]
        #expect(throws: AIClient.CallError.self) { try wire.structuredOutput(from: root) }
    }

    @Test func rejectsTextThatIsNotAJSONObject() {
        let root: [String: Any] = [
            "stop_reason": "end_turn",
            "content": [["type": "text", "text": "Here you go!"]],
        ]
        #expect(throws: AIClient.CallError.self) { try wire.structuredOutput(from: root) }
    }

    @Test func recognisesRefusalAndTruncation() {
        #expect(wire.isRefusal(["stop_reason": "refusal"]))
        #expect(!wire.isRefusal(["stop_reason": "end_turn"]))
        #expect(wire.isTruncated(["stop_reason": "max_tokens"]))
        #expect(!wire.isTruncated(["stop_reason": "end_turn"]))
    }

    @Test func listsModelsWithTheirDisplayNames() {
        let root: [String: Any] = ["data": [
            ["id": "model-a", "display_name": "Model A"],
            ["id": "model-b"],
            ["display_name": "No id"],
        ]]
        #expect(wire.parseModels(from: root) == [
            AIModelInfo(id: "model-a", displayName: "Model A"),
            AIModelInfo(id: "model-b", displayName: "model-b"),
        ])
    }
}
