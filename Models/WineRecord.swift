import Foundation

/// A wine as plain values.
///
/// The stored model is ``Wine``. This is its value-type twin, and where the rules about a wine
/// live: what "drinking a bottle" does, what a search matches, what the sommelier is told. Keeping
/// those here keeps them independent of the database and easy to test.
struct WineRecord: Equatable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var producer: String?
    var vintage: Int?
    var region: String?
    var varietal: String?
    var color: WineColor = .red
    var style: WineStyle = .still
    var sweetness: WineSweetness?
    var notes: String?

    /// Bottles on hand. Zero is allowed: a wine can be kept on record after the last bottle.
    var quantity: Int = 1
    /// Where the bottles are: a rack, a bin, a fridge shelf.
    var location: String?
    /// What one bottle cost, in the user's own currency.
    var price: Double?
    /// The first and last years the wine should be at its best. Either may be missing.
    var drinkFrom: Int?
    var drinkUntil: Int?
    /// The user's own score, 1 to 5.
    var rating: Int?

    var dateAdded: Date = Date()
    /// True once the wine is no longer in the cellar. Finished wines stay on record.
    var isArchived: Bool = false
    /// When the last bottle was drunk, if that is how the wine left the cellar.
    var consumedDate: Date?

    static let quantityRange = 0...9999
    static let ratingRange = 1...5

    // MARK: Leaving and rejoining the cellar

    /// Drink one bottle. The last one moves the wine to Finished and records when.
    mutating func drinkBottle(on date: Date = Date()) {
        guard !isArchived, quantity > 0 else { return }
        quantity -= 1
        if quantity == 0 {
            isArchived = true
            consumedDate = date
        }
    }

    /// Move the wine to Finished without drinking it: given away, sold, lost.
    mutating func archive() {
        isArchived = true
    }

    /// Put a finished wine back in the cellar. It needs a bottle to be there.
    mutating func restore() {
        isArchived = false
        consumedDate = nil
        if quantity == 0 { quantity = 1 }
    }

    // MARK: Drinking window

    func drinkStatus(in year: Int = WineYear.currentYear) -> DrinkStatus {
        DrinkStatus(from: drinkFrom, until: drinkUntil, year: year)
    }

    /// "2024–2030", "From 2024", "Until 2030", or nil when no window is set.
    var drinkWindowText: String? {
        switch (drinkFrom, drinkUntil) {
        case let (from?, until?): return from == until ? String(from) : "\(from)\u{2013}\(until)"
        case let (from?, nil): return "From \(from)"
        case let (nil, until?): return "Until \(until)"
        case (nil, nil): return nil
        }
    }
}

/// Where a wine is in its drinking window.
enum DrinkStatus: Equatable {
    /// No window is set.
    case unknown
    case tooYoung(opens: Int)
    case ready
    case pastPeak(closed: Int)

    init(from: Int?, until: Int?, year: Int) {
        if let from, year < from {
            self = .tooYoung(opens: from)
        } else if let until, year > until {
            self = .pastPeak(closed: until)
        } else if from != nil || until != nil {
            self = .ready
        } else {
            self = .unknown
        }
    }

    /// A short label, or nil when there is nothing to say.
    var label: String? {
        switch self {
        case .unknown: return nil
        case .tooYoung(let opens): return "Hold until \(opens)"
        case .ready: return "Ready to drink"
        case .pastPeak(let closed): return "Past its window (\(closed))"
        }
    }
}
