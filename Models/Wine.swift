import Foundation

struct Wine: Identifiable, Codable {
    let id: UUID
    var name: String
    var color: WineColor
    var style: WineStyle
    var sweetness: Set<WineSweetness>
    var producer: String?
    var vintage: Int?
    var region: String?
    var varietal: String?
    var notes: String?
    var imagePath: String?
    var dateAdded: Date
    var isArchived: Bool 
    var markedForDeletion: Bool = false
    
    init(
        id: UUID = UUID(),
        name: String,
        color: WineColor,
        style: WineStyle,
        sweetness: Set<WineSweetness> = [],
        producer: String? = nil,
        vintage: Int? = nil,
        region: String? = nil,
        varietal: String? = nil,
        notes: String? = nil,
        imagePath: String? = nil,
        dateAdded: Date = Date(),
        isArchived: Bool = false,
        markedForDeletion: Bool = false
    ) {
        self.id = id
        self.name = name
        self.color = color
        self.style = style
        self.sweetness = sweetness
        self.producer = producer
        self.vintage = vintage
        self.region = region
        self.varietal = varietal
        self.notes = notes
        self.imagePath = imagePath
        self.dateAdded = dateAdded
        self.isArchived = isArchived
        self.markedForDeletion = markedForDeletion
    }
}

extension Wine {
    func deleteFlag() -> Wine {
        var copy = self
        copy.isArchived = true
        copy.markedForDeletion = true
        return copy
    }
}

// MARK: Vintage

extension Wine {
    /// Years accepted as a vintage: old enough for any bottle still in a cellar, and no later than
    /// next year, which allows for a clock or a calendar that is slightly off.
    static var plausibleVintages: ClosedRange<Int> {
        1700...(Calendar.current.component(.year, from: Date()) + 1)
    }

    enum VintageError: LocalizedError, Equatable {
        case invalid(String)

        var errorDescription: String? {
            switch self {
            case .invalid(let text):
                return "\u{201C}\(text)\u{201D} isn't a vintage year. Enter four digits, such as 2019, or leave it blank."
            }
        }
    }

    /// The vintage typed into the form: nil when blank, a year when plausible, an error otherwise.
    static func parseVintage(_ input: String) throws -> Int? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let year = Int(trimmed), plausibleVintages.contains(year) else {
            throw VintageError.invalid(trimmed)
        }
        return year
    }
}
