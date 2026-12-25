import SwiftUI

/// One wine in the cellar list.
struct WineRowView: View {
    let wine: Wine

    var body: some View {
        let record = wine.record
        HStack(spacing: 12) {
            thumbnail

            VStack(alignment: .leading, spacing: 3) {
                Text(record.name)
                    .font(.headline)
                    .lineLimit(2)

                if let producer = record.producer {
                    Text(producer)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    WineColorDot(color: record.color)
                    Text(Self.detailLine(for: record))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if !record.isArchived, let note = Self.windowNote(for: record) {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            if !record.isArchived, record.quantity != 1 {
                Text("\u{00D7}\(record.quantity)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(record.quantity) bottles")
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let photo = wine.photo,
           let image = ThumbnailCache.thumbnail(uuid: photo.uuid, data: photo.thumbnailData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.secondarySystemFill))
                .frame(width: 56, height: 56)
                .overlay {
                    Image(systemName: "wineglass")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .accessibilityHidden(true)
        }
    }

    /// "Red · 2018 · Rioja", with whatever the wine has.
    static func detailLine(for record: WineRecord) -> String {
        var parts = [record.color.displayName]
        if record.style != .still { parts.append(record.style.displayName) }
        if let vintage = record.vintage { parts.append(String(vintage)) }
        if let region = record.region { parts.append(region) }
        return parts.joined(separator: " \u{00B7} ")
    }

    /// Worth a line in the list only when there is something to act on.
    static func windowNote(for record: WineRecord, in year: Int = WineYear.currentYear) -> String? {
        let status = record.drinkStatus(in: year)
        switch status {
        case .unknown, .ready: return nil
        case .tooYoung, .pastPeak: return status.label
        }
    }
}
