import Foundation
import Testing
@testable import GroveWineCellar

struct OpenAIWireTests {
    private let wire = OpenAIWire()

    private let request = AIStructuredRequest(
        modelID: "some-model", maxTokens: 1024, systemPrompt: "system", userText: "user",
        image: AIImage(base64: "QUJD", mediaType: "image/jpeg"),
        schema: AISchema(name: "record", description: "Record it.",
                         properties: ["title": ["type": "string"]], required: ["title"]),
        timeout: 60)

    @Test func forcesTheFunctionNamedAfterTheSchema() throws {
        let body = wire.requestBody(for: request)
        let tools = try #require(body["tools"] as? [[String: Any]])
        let function = try #require(tools.first?["function"] as? [String: Any])
        #expect(function["name"] as? String == "record")

        let choice = try #require(body["tool_choice"] as? [String: Any])
        let chosen = try #require(choice["function"] as? [String: Any])
        #expect(chosen["name"] as? String == "record")
    }

    @Test func sendsTheImageAsADataURL() throws {
        let body = wire.requestBody(for: request)
        let messages = try #require(body["messages"] as? [[String: Any]])
        let content = try #require(messages.last?["content"] as? [[String: Any]])
        let image = try #require(content.first?["image_url"] as? [String: Any])
        #expect(image["url"] as? String == "data:image/jpeg;base64,QUJD")
    }

    @Test func parsesTheArgumentsString() throws {
        let root: [String: Any] = ["choices": [[
            "finish_reason": "tool_calls",
            "message": ["tool_calls": [["function": ["name": "record",
                                                     "arguments": "{\"title\": \"hello\"}"]]]],
        ]]]
        let output = try wire.structuredOutput(from: root)
        #expect(output["title"] as? String == "hello")
    }

    @Test func rejectsAResponseWithNoToolCall() {
        let root: [String: Any] = ["choices": [["finish_reason": "stop", "message": ["content": "Hi"]]]]
        #expect(throws: AIClient.CallError.self) { try wire.structuredOutput(from: root) }
    }

    @Test func recognisesRefusalAndTruncation() {
        #expect(wire.isRefusal(["choices": [["message": ["refusal": "No."]]]]))
        #expect(wire.isRefusal(["choices": [["finish_reason": "content_filter", "message": [:] as [String: Any]]]]))
        #expect(wire.isTruncated(["choices": [["finish_reason": "length", "message": [:] as [String: Any]]]]))
    }

    @Test func keepsOnlyChatModels() {
        let root: [String: Any] = ["data": [
            ["id": "gpt-5"], ["id": "text-embedding-3-large"], ["id": "whisper-1"],
            ["id": "gpt-4o-mini"], ["id": "gpt-4o-audio-preview"], ["id": "o3"],
        ]]
        #expect(wire.parseModels(from: root).map(\.id) == ["gpt-4o-mini", "gpt-5", "o3"])
    }
}
