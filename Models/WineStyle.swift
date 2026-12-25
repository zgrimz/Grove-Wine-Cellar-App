import Foundation

/// How a wine is made. The raw value is the stored token; see ``WineColor``.
enum WineStyle: String, CaseIterable, Codable, Identifiable {
    case still
    case sparkling
    case fortified

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .still: return "Still"
        case .sparkling: return "Sparkling"
        case .fortified: return "Fortified"
        }
    }

    /// Resolve a stored token, falling back to `.still` for one this build doesn't know.
    static func stored(_ raw: String?) -> WineStyle {
        raw.flatMap(WineStyle.init(rawValue:)) ?? .still
    }
}
