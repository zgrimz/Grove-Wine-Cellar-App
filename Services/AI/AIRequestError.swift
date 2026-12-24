import Foundation

/// What went wrong with an AI request, in words for the user. Shared by both AI features.
enum AIRequestError: LocalizedError, Equatable {
    case notConfigured(AIProvider)
    case noModelSelected(AIProvider)
    case requestFailed(provider: AIProvider, detail: String)
    case http(provider: AIProvider, status: Int, message: String, isAuthFailure: Bool)
    case refused
    case truncated
    case noUsableAnswer

    init(_ error: AIClient.CallError, provider: AIProvider) {
        switch error {
        case .transport(let detail):
            self = .requestFailed(provider: provider, detail: detail)
        case .http(let status, let message, let isAuthFailure):
            self = .http(provider: provider, status: status, message: message, isAuthFailure: isAuthFailure)
        case .refused: self = .refused
        case .truncated: self = .truncated
        case .noStructuredOutput: self = .noUsableAnswer
        }
    }

    var errorDescription: String? {
        switch self {
        case .notConfigured(let provider):
            return "AI features aren't set up. Turn them on in Settings and add your \(provider.displayName) API key."
        case .noModelSelected(let provider):
            return "No model is chosen for this. Open Settings and pick one of \(provider.displayName)'s models."
        case .requestFailed(let provider, let detail):
            return "Couldn't reach \(provider.displayName): \(detail)"
        case .http(let provider, let status, let message, let isAuthFailure):
            // Whether a status means "bad key" is the provider's call, not a fixed 401.
            if isAuthFailure {
                return "Your \(provider.displayName) API key was rejected (\(status)). Check it in Settings."
            }
            switch status {
            case 404:
                return "\(provider.displayName) doesn't offer the chosen model to this key (404). Pick another model in Settings."
            case 429:
                return "Rate limited by \(provider.displayName) (429). Try again in a moment."
            case 500...:
                return "\(provider.displayName) is having trouble right now (\(status)). Try again in a moment."
            default:
                return "\(provider.displayName) returned an error (\(status)): \(message)"
            }
        case .refused:
            return "The model declined this request."
        case .truncated:
            return "The model ran out of room before it finished. Try another model in Settings."
        case .noUsableAnswer:
            return "The model didn't return a usable answer. Try again."
        }
    }
}
