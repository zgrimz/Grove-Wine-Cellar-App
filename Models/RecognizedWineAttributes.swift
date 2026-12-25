import Foundation

/// What a label scan read from a photo.
struct RecognizedWineAttributes: Equatable {
    var name: String
    var color: WineColor
    var style: WineStyle
    var sweetness: WineSweetness?
    var producer: String?
    var vintage: Int?
    var region: String?
    var varietal: String?
}
