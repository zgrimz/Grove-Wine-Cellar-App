import Foundation

/// Which vendor's API the AI features talk to.
///
/// The user picks one in Settings and it applies to both features. The choice is device-local,
/// because the API key it depends on is device-local. See ``AISettings``.
enum AIProvider: String, CaseIterable, Identifiable {
    case anthropic
    case openai

    var id: String { rawValue }

    /// Resolve a stored raw value. Never force-unwrap something that round-trips through storage:
    /// a value written by a newer build lands on the provider this app starts with rather than
    /// crashing.
    static func named(_ raw: String?) -> AIProvider {
        guard let raw, let provider = AIProvider(rawValue: raw) else { return .anthropic }
        return provider
    }

    var displayName: String {
        switch self {
        case .anthropic: return "Anthropic"
        case .openai: return "OpenAI"
        }
    }

    /// Keychain account for this provider's key. Each provider keeps its own, so switching back
    /// and forth never costs the user a re-paste.
    ///
    /// Changing either string would strand every existing user's key. See the warning in
    /// ``KeychainStore``.
    var keychainAccount: String {
        switch self {
        case .anthropic: return "anthropic.apiKey"
        case .openai: return "openai.apiKey"
        }
    }

    var keyFieldLabel: String {
        switch self {
        case .anthropic: return "Anthropic API Key"
        case .openai: return "OpenAI API Key"
        }
    }

    /// Where the user creates a key, as the Settings footer prints it: a host and path, not a URL.
    var apiKeyPageAddress: String {
        switch self {
        case .anthropic: return "platform.claude.com/settings/keys"
        case .openai: return "platform.openai.com/api-keys"
        }
    }

    var wire: AIWireFormat {
        switch self {
        case .anthropic: return AnthropicWire()
        case .openai: return OpenAIWire()
        }
    }
}
