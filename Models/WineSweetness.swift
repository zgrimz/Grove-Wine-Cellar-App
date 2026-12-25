import Foundation

/// How sweet a wine is. The raw value is the stored token; see ``WineColor``.
enum WineSweetness: String, CaseIterable, Codable, Identifiable {
    case dry
    case offDry = "off_dry"
    case sweet
    case dessert

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dry: return "Dry"
        case .offDry: return "Off-Dry"
        case .sweet: return "Sweet"
        case .dessert: return "Dessert"
        }
    }

    /// Resolve a stored token. Nil for none, and for one this build doesn't know.
    static func stored(_ raw: String?) -> WineSweetness? {
        raw.flatMap(WineSweetness.init(rawValue:))
    }
}
