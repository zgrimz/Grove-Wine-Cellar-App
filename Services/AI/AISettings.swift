import Foundation
import Observation

/// User-configurable settings for the app's optional AI features.
///
/// Two storage tiers, chosen by what the data is:
/// - **Keychain, device-local**: the API keys (``KeychainStore``). One per provider, all kept at
///   once so switching providers never costs the user a re-paste.
/// - **`UserDefaults`, device-local**: everything else. The on/off flag, the selected provider,
///   and the per-provider model choices.
///
/// Nothing in here should ever sync. The on/off flag and the model choices all hang off the one
/// thing that is device-local and must stay that way, the API key.
@Observable
final class AISettings {
    /// The one instance the app uses. Views bind to it and the view models read it.
    static let shared = AISettings()

    /// The master switch for every AI feature. Off by default: these are the features that send
    /// the user's content to a third party.
    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Keys.enabled) }
    }

    /// When the user accepted the AI disclosure, the alert Settings presents before the Enable AI
    /// Features switch turns on. A record of that consent: nothing in the app reads it back, and
    /// Delete API Keys leaves it in place.
    static let disclosureAcknowledgedDateKey = "ai.disclosureAcknowledgedDate"

    /// Which vendor both AI features talk to.
    var provider: AIProvider {
        didSet { defaults.set(provider.rawValue, forKey: Keys.provider) }
    }

    // MARK: API keys

    // One stored property per provider rather than a single value swapped on provider change.
    // That is a safety property, not a style preference: `KeychainStore.set("")` deletes the item,
    // so with one swapped property the didSet ordering decides whether the outgoing provider's key
    // is written or erased. Split like this, that failure is not expressible.

    var anthropicKey: String {
        didSet { KeychainStore.set(anthropicKey, for: AIProvider.anthropic.keychainAccount) }
    }

    var openAIKey: String {
        didSet { KeychainStore.set(openAIKey, for: AIProvider.openai.keychainAccount) }
    }

    /// The active provider's key. Computed, so it cannot drift out of step with `provider`.
    var apiKey: String {
        get { key(for: provider) }
        set { setKey(newValue, for: provider) }
    }

    func key(for provider: AIProvider) -> String {
        switch provider {
        case .anthropic: return anthropicKey
        case .openai: return openAIKey
        }
    }

    func setKey(_ value: String, for provider: AIProvider) {
        switch provider {
        case .anthropic: anthropicKey = value
        case .openai: openAIKey = value
        }
    }

    /// True when the active provider has a non-blank key.
    var hasAPIKey: Bool { !trimmedKey.isEmpty }

    /// The key as it goes on the wire. Trims newlines too: a pasted key often ends in one, and a
    /// newline is invalid in an HTTP header value.
    var trimmedKey: String { apiKey.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// True when label scanning is set up end to end: switched on, a key present, and a model
    /// chosen. The model has to be part of this. Model ids come from the provider's own list
    /// rather than a built-in default (see ``AIModelCatalog``), so "key but no model yet" is a
    /// real state a new user passes through.
    var canScanLabels: Bool { isEnabled && hasAPIKey && hasScanningModel }

    /// True when the sommelier has everything it needs.
    var canPair: Bool { isEnabled && hasAPIKey && hasPairingModel }

    var hasScanningModel: Bool { !scanningModelID.isEmpty }
    var hasPairingModel: Bool { !pairingModelID.isEmpty }

    /// Everything one request needs, or the reason it can't be made.
    func credentials(for role: AIModelCatalog.ModelRole) throws -> Credentials {
        guard isEnabled, hasAPIKey else { throw AIRequestError.notConfigured(provider) }
        let modelID: String
        switch role {
        case .labelScanning: modelID = scanningModelID
        case .pairing: modelID = pairingModelID
        }
        let trimmedModel = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedModel.isEmpty else { throw AIRequestError.noModelSelected(provider) }
        return Credentials(provider: provider, apiKey: trimmedKey, modelID: trimmedModel)
    }

    struct Credentials {
        var provider: AIProvider
        var apiKey: String
        var modelID: String
    }

    /// Providers with a key stored on this device, whichever one is currently selected.
    ///
    /// Deliberately not scoped to `provider`: keys are kept per provider, so a user can have a key
    /// stored for a provider the picker isn't showing. A deletion control has to reach every
    /// stored key, or it leaves one behind and reports success.
    var storedKeyProviders: [AIProvider] {
        AIProvider.allCases.filter { !key(for: $0).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var hasAnyStoredKey: Bool { !storedKeyProviders.isEmpty }

    /// Erase every stored API key, model choice, and cached model list.
    ///
    /// Turning AI off is not deletion: the switch stops future requests and deliberately keeps the
    /// setup. This is how a user who wants the secret gone says so. Leaves `isEnabled` and the
    /// disclosure-acknowledgment date alone.
    func deleteAllCredentials() {
        for provider in AIProvider.allCases {
            // An empty key deletes the Keychain item.
            setKey("", for: provider)
            defaults.removeObject(forKey: Keys.scanningModel(provider))
            defaults.removeObject(forKey: Keys.pairingModel(provider))
        }
        // `persist` skips absent entries, so emptying the dictionaries alone would leave the
        // defaults keys behind. They are removed above; these keep memory in step.
        scanningModels = [:]
        pairingModels = [:]

        AIModelCatalog.forgetAll()
        AppLog.info(.ai, "AI credentials deleted at the user's request")
    }

    // MARK: Model selection

    /// Selected model for label scanning with the current provider.
    ///
    /// Empty until one is chosen. There is no hardcoded fallback on purpose: a built-in id that the
    /// provider has since retired would look like a working setting and fail only on first use, so
    /// Settings fills this in from the provider's own list instead (see ``AIModelCatalog``).
    var scanningModelID: String {
        get { scanningModels[provider.rawValue] ?? "" }
        set { scanningModels[provider.rawValue] = newValue }
    }

    /// Selected model for the sommelier. Independent of the scanning model: scanning leans on
    /// vision, pairing on reasoning, so the cost/quality sweet spots differ.
    var pairingModelID: String {
        get { pairingModels[provider.rawValue] ?? "" }
        set { pairingModels[provider.rawValue] = newValue }
    }

    private var scanningModels: [String: String] {
        didSet { persist(scanningModels, under: Keys.scanningModel) }
    }

    private var pairingModels: [String: String] {
        didSet { persist(pairingModels, under: Keys.pairingModel) }
    }

    // MARK: Storage keys

    private enum Keys {
        static let enabled = "ai.enabled"
        static let provider = "ai.provider"

        static func scanningModel(_ provider: AIProvider) -> String {
            "ai.labelScanning.modelID.\(provider.rawValue)"
        }

        static func pairingModel(_ provider: AIProvider) -> String {
            "ai.pairing.modelID.\(provider.rawValue)"
        }

        // Written by builds that kept the Anthropic key and a hardcoded model id in UserDefaults.
        // Read once by `migrateLegacyKey`, never written.
        static let legacyAPIKey = "claudeAPIKey"
        static let legacyModel = "claudeModel"
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        Self.migrateLegacyKey(in: defaults)

        isEnabled = defaults.bool(forKey: Keys.enabled)
        provider = AIProvider.named(defaults.string(forKey: Keys.provider))

        anthropicKey = KeychainStore.get(AIProvider.anthropic.keychainAccount) ?? ""
        openAIKey = KeychainStore.get(AIProvider.openai.keychainAccount) ?? ""

        var scanning: [String: String] = [:]
        var pairing: [String: String] = [:]
        for provider in AIProvider.allCases {
            scanning[provider.rawValue] = defaults.string(forKey: Keys.scanningModel(provider))
            pairing[provider.rawValue] = defaults.string(forKey: Keys.pairingModel(provider))
        }
        // Observers don't run during init, so these assignments don't write anything back.
        scanningModels = scanning
        pairingModels = pairing
    }

    /// Move the key an earlier build kept in `UserDefaults` into the Keychain.
    ///
    /// The plain-text copy is removed only once the Keychain reads the key back, so a Keychain
    /// that can't be written costs nothing: the move is tried again on the next launch. Never
    /// replaces a key already in the Keychain. The old model id is dropped rather than carried
    /// over: every id those builds offered has been retired by Anthropic.
    ///
    /// Leaves AI switched off. Those builds had no disclosure, so the user turns it on in Settings
    /// and sees one.
    static func migrateLegacyKey(in defaults: UserDefaults) {
        defaults.removeObject(forKey: Keys.legacyModel)
        guard let legacy = defaults.string(forKey: Keys.legacyAPIKey) else { return }

        let account = AIProvider.anthropic.keychainAccount
        let trimmed = legacy.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, KeychainStore.get(account) == nil {
            KeychainStore.set(trimmed, for: account)
            guard KeychainStore.get(account) == trimmed else {
                AppLog.error(.app, "Couldn't move the API key into the Keychain; will retry next launch")
                return
            }
        }
        defaults.removeObject(forKey: Keys.legacyAPIKey)
    }

    private func persist(_ models: [String: String], under key: (AIProvider) -> String) {
        for provider in AIProvider.allCases {
            guard let value = models[provider.rawValue] else { continue }
            defaults.set(value, forKey: key(provider))
        }
    }
}
