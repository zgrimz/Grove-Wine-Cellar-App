import Foundation
import Testing
@testable import GroveWineCellar

struct AIModelCatalogTests {
    private func models(_ ids: String...) -> [AIModelInfo] {
        ids.map { AIModelInfo(id: $0, displayName: $0) }
    }

    @Test func labelScanningPrefersTheQuickModel() {
        let offered = models("claude-opus-9", "claude-sonnet-9", "claude-haiku-9")
        #expect(AIModelCatalog.preferred(from: offered, for: .labelScanning) == "claude-haiku-9")
    }

    @Test func pairingPrefersTheCapableModel() {
        let offered = models("claude-haiku-9", "claude-sonnet-9", "claude-opus-9")
        #expect(AIModelCatalog.preferred(from: offered, for: .pairing) == "claude-opus-9")
    }

    @Test func takesTheFirstOfSeveralMatches() {
        // Providers list newest first.
        let offered = models("claude-haiku-9", "claude-haiku-8")
        #expect(AIModelCatalog.preferred(from: offered, for: .labelScanning) == "claude-haiku-9")
    }

    @Test func fallsBackToTheFirstModelForUnknownNames() {
        let offered = models("mystery-large", "mystery-small")
        #expect(AIModelCatalog.preferred(from: offered, for: .pairing) == "mystery-large")
    }

    @Test func hasNoPreferenceUntilModelsAreFetched() {
        #expect(AIModelCatalog.preferred(from: [], for: .pairing) == nil)
    }
}
