import Foundation

/// Reading a year a person typed: a vintage, or one end of a drinking window.
enum WineYear {
    static var currentYear: Int { Calendar.current.component(.year, from: Date()) }

    /// Years accepted as a vintage: old enough for any bottle still in a cellar, and no later than
    /// next year, which allows for a clock or a calendar that is slightly off.
    static var plausibleVintages: ClosedRange<Int> { 1700...(currentYear + 1) }

    /// Years accepted for a drinking window. It can open in the past and close decades from now.
    static var plausibleDrinkingYears: ClosedRange<Int> { 1700...(currentYear + 100) }

    enum Field: String, Equatable {
        case vintage = "a vintage"
        case drinkFrom = "a year to drink from"
        case drinkUntil = "a year to drink by"
    }

    enum ParseError: LocalizedError, Equatable {
        case invalid(text: String, field: Field)

        var errorDescription: String? {
            switch self {
            case .invalid(let text, let field):
                return "\u{201C}\(text)\u{201D} isn't \(field.rawValue). Enter four digits, such as 2019, or leave it blank."
            }
        }
    }

    /// The year typed into a field: nil when blank, a year when it is in `range`, an error otherwise.
    static func parse(_ input: String, as field: Field) throws -> Int? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let range = field == .vintage ? plausibleVintages : plausibleDrinkingYears
        guard let year = Int(trimmed), range.contains(year) else {
            throw ParseError.invalid(text: trimmed, field: field)
        }
        return year
    }
}
