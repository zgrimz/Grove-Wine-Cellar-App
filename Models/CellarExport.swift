import Foundation

/// The cellar as a CSV file, for a spreadsheet or a backup the user holds themselves.
enum CellarExport {
    static let fileName = "Wine Cellar.csv"

    static let columns = [
        "Name", "Producer", "Vintage", "Color", "Style", "Sweetness", "Region", "Varietal",
        "Bottles", "Location", "Price", "Drink From", "Drink Until", "Rating",
        "Date Added", "Finished", "Date Finished", "Notes",
    ]

    /// One header row, then one row per wine, in the order given. Lines end in CRLF and fields are
    /// quoted where they need to be, as RFC 4180 describes, so notes with commas or line breaks
    /// survive a round trip through a spreadsheet.
    static func csv(_ records: [WineRecord]) -> String {
        ([columns] + records.map(row)).map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\r\n") + "\r\n"
    }

    /// The CSV as the bytes of a file. It starts with a byte-order mark, which is how Excel knows
    /// the file is UTF-8 and shows "Rosé" as written.
    static func fileData(_ records: [WineRecord]) -> Data {
        Data(("\u{FEFF}" + csv(records)).utf8)
    }

    private static func row(_ record: WineRecord) -> [String] {
        [
            record.name,
            record.producer ?? "",
            record.vintage.map(String.init) ?? "",
            record.color.displayName,
            record.style.displayName,
            record.sweetness?.displayName ?? "",
            record.region ?? "",
            record.varietal ?? "",
            String(record.quantity),
            record.location ?? "",
            record.price.map(WineDraft.priceText) ?? "",
            record.drinkFrom.map(String.init) ?? "",
            record.drinkUntil.map(String.init) ?? "",
            record.rating.map(String.init) ?? "",
            day(record.dateAdded),
            record.isArchived ? "Yes" : "",
            record.consumedDate.map(day) ?? "",
            record.notes ?? "",
        ]
    }

    private static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// The calendar day in the user's own time zone, as YYYY-MM-DD.
    private static func day(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
