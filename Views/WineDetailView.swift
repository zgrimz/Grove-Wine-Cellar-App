import SwiftUI
import SwiftData

/// Everything about one wine, with the actions that change it.
struct WineDetailView: View {
    let wine: Wine

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var image: UIImage?
    @State private var showingEdit = false
    @State private var showingPhoto = false
    @State private var showingDeleteConfirm = false
    @State private var errorMessage: String?
    /// Set the moment Delete is confirmed, so the screen stops reading a wine that is going away.
    @State private var wasDeleted = false

    var body: some View {
        // A wine deleted here, or on another device while this screen is open, has nothing left
        // to show, and reading a deleted model's values is an error.
        if wasDeleted || wine.isDeleted || wine.modelContext == nil {
            ContentUnavailableView("This Wine Was Deleted", systemImage: "trash")
        } else {
            content(wine.record)
        }
    }

    private func content(_ record: WineRecord) -> some View {
        List {
            header(record)

            Section("Details") {
                LabeledContent("Color") {
                    HStack(spacing: 6) {
                        WineColorDot(color: record.color)
                        Text(record.color.displayName)
                    }
                }
                LabeledContent("Style", value: record.style.displayName)
                if let sweetness = record.sweetness {
                    LabeledContent("Sweetness", value: sweetness.displayName)
                }
                if let vintage = record.vintage {
                    LabeledContent("Vintage", value: String(vintage))
                }
                if let region = record.region {
                    LabeledContent("Region", value: region)
                }
                if let varietal = record.varietal {
                    LabeledContent("Varietal", value: varietal)
                }
            }

            Section("Cellar") {
                LabeledContent("Bottles", value: String(record.quantity))
                if let location = record.location {
                    LabeledContent("Location", value: location)
                }
                if let price = record.price {
                    LabeledContent("Price per Bottle", value: Self.priceText(price))
                }
                if let window = record.drinkWindowText {
                    LabeledContent("Drinking Window") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(window)
                            if let status = record.drinkStatus().label {
                                Text(status)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                LabeledContent("Rating") {
                    RatingView(rating: record.rating) { newRating in
                        wine.rating = newRating
                        save()
                    }
                }
                LabeledContent("Added", value: record.dateAdded.formatted(date: .abbreviated, time: .omitted))
                if let finished = record.consumedDate {
                    LabeledContent("Finished", value: finished.formatted(date: .abbreviated, time: .omitted))
                }
            }

            if let notes = record.notes {
                Section("Notes") {
                    Text(notes)
                        .textSelection(.enabled)
                }
            }

            actions(record)
        }
        .navigationTitle(record.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { showingEdit = true }
            }
        }
        .task(id: wine.photo?.uuid) {
            image = wine.photo.flatMap { UIImage(data: $0.imageData) }
        }
        .sheet(isPresented: $showingEdit) {
            NavigationStack {
                WineFormView(wine: wine)
            }
        }
        .fullScreenCover(isPresented: $showingPhoto) {
            if let image {
                PhotoViewer(image: image)
            }
        }
        .confirmationDialog("Delete \u{201C}\(record.name)\u{201D}?", isPresented: $showingDeleteConfirm,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) { delete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the wine and its photo. It can\u{2019}t be undone.")
        }
        .alert("Something Went Wrong", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Sections

    private func header(_ record: WineRecord) -> some View {
        Section {
            VStack(spacing: 12) {
                if let image {
                    Button {
                        showingPhoto = true
                    } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Label photo")
                    .accessibilityHint("Shows the photo full screen")
                }

                VStack(spacing: 4) {
                    Text(record.name)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                    if let producer = record.producer {
                        Text(producer)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    if record.isArchived {
                        Text("Finished")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func actions(_ record: WineRecord) -> some View {
        Section {
            if !record.isArchived, record.quantity > 0 {
                Button {
                    wine.change { $0.drinkBottle() }
                    save()
                } label: {
                    Label("Drank a Bottle", systemImage: "wineglass")
                }
            }

            Button {
                wine.change { record.isArchived ? $0.restore() : $0.archive() }
                save()
            } label: {
                if record.isArchived {
                    Label("Move Back to Cellar", systemImage: "arrow.uturn.backward")
                } else {
                    Label("Move to Finished", systemImage: "archivebox")
                }
            }

            Button(role: .destructive) {
                showingDeleteConfirm = true
            } label: {
                Label("Delete Wine", systemImage: "trash")
            }
        } footer: {
            if !record.isArchived, record.quantity == 1 {
                Text("Drinking the last bottle moves this wine to Finished.")
            }
        }
    }

    // MARK: Actions

    private func delete() {
        let context = modelContext
        wasDeleted = true
        dismiss()
        context.delete(wine)
        do {
            try context.save()
        } catch {
            context.rollback()
            AppLog.error(.data, "A wine couldn't be deleted", error)
        }
    }

    private func save() {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            AppLog.error(.data, "A cellar change failed", error)
            errorMessage = "Your change couldn\u{2019}t be saved. \(error.localizedDescription)"
        }
    }

    static func priceText(_ price: Double) -> String {
        price.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }
}
