import Foundation

/// What the cellar list is showing: which wines, matching what, in what order.
struct CellarQuery: Equatable {
    enum Scope: String, CaseIterable, Identifiable {
        case cellar
        case finished

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .cellar: return "In Cellar"
            case .finished: return "Finished"
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable {
        case dateAdded
        case name
        case producer
        case vintage
        case rating

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .dateAdded: return "Date Added"
            case .name: return "Name"
            case .producer: return "Producer"
            case .vintage: return "Vintage"
            case .rating: return "Rating"
            }
        }
    }

    var searchText = ""
    var scope: Scope = .cellar
    var color: WineColor?
    var style: WineStyle?
    var sort: Sort = .dateAdded

    /// True when a colour or style filter is hiding wines. Search and scope have their own controls.
    var hasActiveFilters: Bool { color != nil || style != nil }

    mutating func clearFilters() {
        color = nil
        style = nil
    }

    // MARK: Matching

    func matches(_ record: WineRecord) -> Bool {
        guard record.isArchived == (scope == .finished) else { return false }
        if let color, record.color != color { return false }
        if let style, record.style != style { return false }
        return matchesSearch(record)
    }

    /// Every word typed has to appear somewhere in the wine. Case and accents are ignored, so
    /// "rose" finds "Rosé".
    private func matchesSearch(_ record: WineRecord) -> Bool {
        let words = Self.fold(searchText).split(separator: " ")
        guard !words.isEmpty else { return true }
        let haystack = Self.fold([
            record.name, record.producer, record.region, record.varietal, record.notes,
            record.location, record.vintage.map(String.init), record.color.displayName,
            record.style.displayName,
        ].compactMap { $0 }.joined(separator: " "))
        return words.allSatisfy { haystack.contains($0) }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    // MARK: Ordering

    /// The items to show, in order. Generic so the list can pass its stored wines and get those
    /// same objects back.
    func apply<Item>(to items: [Item], record: (Item) -> WineRecord) -> [Item] {
        items.map { (item: $0, record: record($0)) }
            .filter { matches($0.record) }
            .sorted { comesBefore($0.record, $1.record) }
            .map(\.item)
    }

    /// Wines missing the sorted value go last, and ties fall back to name, so the order is stable.
    private func comesBefore(_ a: WineRecord, _ b: WineRecord) -> Bool {
        switch sort {
        case .dateAdded:
            if a.dateAdded != b.dateAdded { return a.dateAdded > b.dateAdded }
        case .name:
            break
        case .producer:
            if let result = Self.order(a.producer, b.producer, by: Self.textBefore) { return result }
        case .vintage:
            if let result = Self.order(a.vintage, b.vintage, by: >) { return result }
        case .rating:
            if let result = Self.order(a.rating, b.rating, by: >) { return result }
        }
        if a.name != b.name { return Self.textBefore(a.name, b.name) }
        return a.id.uuidString < b.id.uuidString
    }

    /// Nil when the two are equal, so the caller can fall through to the tie-break.
    private static func order<Value: Equatable>(_ a: Value?, _ b: Value?,
                                                by before: (Value, Value) -> Bool) -> Bool? {
        switch (a, b) {
        case let (a?, b?): return a == b ? nil : before(a, b)
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return nil
        }
    }

    private static func textBefore(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedAscending
    }

    // MARK: Totals

    /// "12 wines · 31 bottles" for the wines shown.
    static func summary(of records: [WineRecord]) -> String {
        let wines = records.count
        let bottles = records.reduce(0) { $0 + $1.quantity }
        let wineText = "\(wines) wine\(wines == 1 ? "" : "s")"
        let bottleText = "\(bottles) bottle\(bottles == 1 ? "" : "s")"
        return "\(wineText) \u{00B7} \(bottleText)"
    }
}
