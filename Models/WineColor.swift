import Foundation

/// A wine's colour.
///
/// The raw value is the stored token and what the AI schema offers. It never changes; the text a
/// person reads is `displayName`, which can be reworded or translated freely.
enum WineColor: String, CaseIterable, Codable, Identifiable {
    case red
    case white
    case rose
    case orange
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .red: return "Red"
        case .white: return "White"
        case .rose: return "Rosé"
        case .orange: return "Orange"
        case .other: return "Other"
        }
    }

    /// Resolve a stored token. One this build doesn't know, written by a newer build on another
    /// device, reads as `.other` rather than failing.
    static func stored(_ raw: String?) -> WineColor {
        raw.flatMap(WineColor.init(rawValue:)) ?? .other
    }
}
