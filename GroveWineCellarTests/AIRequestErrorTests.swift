import Foundation
import Testing
@testable import GroveWineCellar

struct AIRequestErrorTests {
    @Test func aRejectedKeyPointsAtSettings() {
        let error = AIRequestError(.http(status: 401, message: "invalid x-api-key", isAuthFailure: true),
                                   provider: .anthropic)
        let text = error.localizedDescription
        #expect(text.contains("API key was rejected"))
        #expect(text.contains("Settings"))
        #expect(!text.contains("invalid x-api-key"))
    }

    @Test func aMissingModelPointsAtTheModelPicker() {
        let error = AIRequestError(.http(status: 404, message: "model: gone", isAuthFailure: false),
                                   provider: .anthropic)
        #expect(error.localizedDescription.contains("Pick another model"))
    }

    @Test func rateLimitsAndOutagesSayToTryAgain() {
        for status in [429, 500, 529] {
            let error = AIRequestError(.http(status: status, message: "", isAuthFailure: false),
                                       provider: .openai)
            #expect(error.localizedDescription.contains("Try again"), "status \(status)")
        }
    }

    @Test func otherStatusesShowTheProvidersMessage() {
        let error = AIRequestError(.http(status: 400, message: "bad schema", isAuthFailure: false),
                                   provider: .anthropic)
        #expect(error.localizedDescription.contains("bad schema"))
    }

    @Test func everyCallErrorHasWording() {
        let errors: [AIClient.CallError] = [.transport("offline"), .refused, .truncated, .noStructuredOutput]
        for error in errors {
            #expect(!AIRequestError(error, provider: .anthropic).localizedDescription.isEmpty)
        }
    }
}
