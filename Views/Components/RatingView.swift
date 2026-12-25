import SwiftUI

/// Five stars showing a 1-to-5 rating. With `onChange`, each star is a button: tapping one sets
/// the rating, and tapping the current rating again clears it.
struct RatingView: View {
    let rating: Int?
    var onChange: ((Int?) -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            ForEach(WineRecord.ratingRange, id: \.self) { value in
                if let onChange {
                    Button {
                        onChange(rating == value ? nil : value)
                    } label: {
                        star(filled: value <= (rating ?? 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(value) star\(value == 1 ? "" : "s")")
                    .accessibilityAddTraits(rating == value ? .isSelected : [])
                } else {
                    star(filled: value <= (rating ?? 0))
                }
            }
        }
        .accessibilityElement(children: onChange == nil ? .ignore : .contain)
        .accessibilityLabel("Rating")
        .accessibilityValue(rating.map { "\($0) out of 5" } ?? "Not rated")
    }

    private func star(filled: Bool) -> some View {
        Image(systemName: filled ? "star.fill" : "star")
            .foregroundStyle(filled ? Color.yellow : Color.secondary)
    }
}
