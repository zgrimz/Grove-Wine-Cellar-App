import SwiftUI

extension WineColor {
    /// The one colour used to stand for each wine colour, everywhere in the app.
    ///
    /// Only ever drawn as a filled shape next to the colour's name. Never as text, and never as
    /// the only cue: pale yellow text on a pale background is unreadable, and colour alone says
    /// nothing to someone who can't tell red from rosé.
    var swatch: Color {
        switch self {
        case .red: return Color(red: 0.55, green: 0.09, blue: 0.20)
        case .white: return Color(red: 0.93, green: 0.85, blue: 0.52)
        case .rose: return Color(red: 0.95, green: 0.60, blue: 0.66)
        case .orange: return Color(red: 0.89, green: 0.55, blue: 0.20)
        case .other: return Color(.systemGray)
        }
    }
}

/// A small filled circle in a wine colour's swatch. Decorative: put the colour's name beside it.
struct WineColorDot: View {
    let color: WineColor
    var size: CGFloat = 10

    var body: some View {
        Circle()
            .fill(color.swatch)
            // An outline, so the pale swatches still show on a light background.
            .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 0.5))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
