import Foundation
import Testing
@testable import GroveWineCellar

struct CellarExportTests {
    private func lines(_ records: [WineRecord]) -> [String] {
        CellarExport.csv(records).components(separatedBy: "\r\n")
    }

    @Test func theFirstRowNamesTheColumns() {
        let rows = lines([])
        #expect(rows[0] == CellarExport.columns.joined(separator: ","))
        #expect(rows.count == 2, "a header row and the empty line after the final line break")
        #expect(rows[1].isEmpty)
    }

    @Test func aWineBecomesOneRow() {
        let wine = WineRecord(name: "Hillside Red", producer: "Example Estate", vintage: 2018,
                              region: "Rioja", varietal: "Tempranillo", color: .rose, style: .sparkling,
                              sweetness: .offDry, notes: "Decant", quantity: 3, location: "Rack B",
                              price: 24.5, drinkFrom: 2024, drinkUntil: 2030, rating: 4)
        let fields = lines([wine])[1].components(separatedBy: ",")
        #expect(fields.count == CellarExport.columns.count)
        #expect(Array(fields[0...13]) == [
            "Hillside Red", "Example Estate", "2018", "Rosé", "Sparkling", "Off-Dry", "Rioja",
            "Tempranillo", "3", "Rack B", "24.50", "2024", "2030", "4",
        ])
        #expect(fields[15].isEmpty, "not finished")
        #expect(fields[17] == "Decant")
    }

    @Test func fieldsWithCommasQuotesOrLineBreaksAreQuoted() {
        let wine = WineRecord(name: "Red, White & \"Blue\"", notes: "Line one\nLine two")
        let csv = CellarExport.csv([wine])
        #expect(csv.contains("\"Red, White & \"\"Blue\"\"\""))
        #expect(csv.contains("\"Line one\nLine two\""))
    }

    @Test func aFinishedWineSaysSoAndWhen() {
        var wine = WineRecord(name: "Last Bottle", quantity: 1)
        wine.drinkBottle(on: Date())
        let fields = lines([wine])[1].components(separatedBy: ",")
        #expect(fields[15] == "Yes")
        #expect(fields[16].count == 10, "YYYY-MM-DD")
        #expect(fields[16] == fields[14], "added and finished on the same day")
    }

    @Test func theFileStartsWithAByteOrderMarkSoExcelReadsAccents() {
        let data = CellarExport.fileData([WineRecord(name: "Rosé")])
        #expect(Array(data.prefix(3)) == [0xEF, 0xBB, 0xBF])
        #expect(String(decoding: data, as: UTF8.self).contains("Rosé"))
    }

    @Test func rowsKeepTheOrderGiven() {
        let rows = lines([WineRecord(name: "B"), WineRecord(name: "A")])
        #expect(rows[1].hasPrefix("B,"))
        #expect(rows[2].hasPrefix("A,"))
    }
}
