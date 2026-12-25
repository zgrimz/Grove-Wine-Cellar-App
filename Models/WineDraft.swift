import Foundation

/// The add/edit form's contents: what the user has typed, before any of it is checked.
///
/// Years and the price are text here because that is what the fields hold. ``validated(onto:)``
/// turns the draft into a ``WineRecord`` or says what is wrong with it.
struct WineDraft: Equatable {
    var name = ""
    var producer = ""
    var vintage = ""
    var region = ""
    var varietal = ""
    var color: WineColor = .red
    var style: WineStyle = .still
    var sweetness: WineSweetness?
    var notes = ""
    var quantity = 1
    var location = ""
    var price = ""
    var drinkFrom = ""
    var drinkUntil = ""
    var rating: Int?

    init() {}

    init(_ record: WineRecord) {
        name = record.name
        producer = record.producer ?? ""
        vintage = record.vintage.map(String.init) ?? ""
        region = record.region ?? ""
        varietal = record.varietal ?? ""
        color = record.color
        style = record.style
        sweetness = record.sweetness
        notes = record.notes ?? ""
        quantity = record.quantity
        location = record.location ?? ""
        price = record.price.map(Self.priceText) ?? ""
        drinkFrom = record.drinkFrom.map(String.init) ?? ""
        drinkUntil = record.drinkUntil.map(String.init) ?? ""
        rating = record.rating
    }

    /// A name is the one thing a wine must have.
    var hasName: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    // MARK: Label scan

    /// Take what a label scan read.
    ///
    /// A new wine takes everything the label gave. With `onlyBlanks`, used when editing, the draft
    /// keeps what it already has and takes only what is blank, so swapping a photo never replaces
    /// details the user entered.
    mutating func apply(_ attributes: RecognizedWineAttributes, onlyBlanks: Bool) {
        if onlyBlanks {
            if producer.isEmpty { producer = attributes.producer ?? "" }
            if vintage.isEmpty { vintage = attributes.vintage.map(String.init) ?? "" }
            if region.isEmpty { region = attributes.region ?? "" }
            if varietal.isEmpty { varietal = attributes.varietal ?? "" }
            if sweetness == nil { sweetness = attributes.sweetness }
        } else {
            name = attributes.name
            color = attributes.color
            style = attributes.style
            sweetness = attributes.sweetness
            producer = attributes.producer ?? ""
            vintage = attributes.vintage.map(String.init) ?? ""
            region = attributes.region ?? ""
            varietal = attributes.varietal ?? ""
        }
    }

    // MARK: Validation

    enum ValidationError: LocalizedError, Equatable {
        case missingName
        case invalidPrice(String)
        case windowBackwards(from: Int, until: Int)

        var errorDescription: String? {
            switch self {
            case .missingName:
                return "Give the wine a name."
            case .invalidPrice(let text):
                return "\u{201C}\(text)\u{201D} isn't a price. Enter a number, such as 24.50, or leave it blank."
            case .windowBackwards(let from, let until):
                return "The drinking window ends (\(until)) before it starts (\(from))."
            }
        }
    }

    /// The draft as a record, laid over `base` so the wine keeps its identity and history.
    func validated(onto base: WineRecord? = nil) throws -> WineRecord {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw ValidationError.missingName }

        let vintageYear = try WineYear.parse(vintage, as: .vintage)
        let from = try WineYear.parse(drinkFrom, as: .drinkFrom)
        let until = try WineYear.parse(drinkUntil, as: .drinkUntil)
        if let from, let until, from > until {
            throw ValidationError.windowBackwards(from: from, until: until)
        }

        var record = base ?? WineRecord(name: trimmedName)
        record.name = trimmedName
        record.producer = Self.nilIfBlank(producer)
        record.vintage = vintageYear
        record.region = Self.nilIfBlank(region)
        record.varietal = Self.nilIfBlank(varietal)
        record.color = color
        record.style = style
        record.sweetness = sweetness
        record.notes = Self.nilIfBlank(notes)
        record.quantity = min(max(quantity, WineRecord.quantityRange.lowerBound), WineRecord.quantityRange.upperBound)
        record.location = Self.nilIfBlank(location)
        record.price = try Self.parsePrice(price)
        record.drinkFrom = from
        record.drinkUntil = until
        record.rating = rating.flatMap { WineRecord.ratingRange.contains($0) ? $0 : nil }
        return record
    }

    private static func nilIfBlank(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// A price as typed: digits with either a point or a comma for the decimals. Currency symbols
    /// and spaces are ignored, so "$24.50" and "24,50 €" both read as 24.5.
    static func parsePrice(_ input: String) throws -> Double? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let digits = trimmed.filter { $0.isNumber || $0 == "." || $0 == "," }
            .replacingOccurrences(of: ",", with: ".")
        guard !digits.isEmpty, digits.filter({ $0 == "." }).count <= 1,
              let value = Double(digits), value.isFinite, value >= 0,
              !trimmed.contains("-") else {
            throw ValidationError.invalidPrice(trimmed)
        }
        return value
    }

    /// A stored price as the form shows it: no trailing ".0", and no more than two decimals.
    static func priceText(_ price: Double) -> String {
        if price == price.rounded() { return String(Int(price)) }
        return String(format: "%.2f", price)
    }
}
