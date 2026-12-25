import SwiftUI
import SwiftData
import PhotosUI

/// The form that adds a wine, or edits one.
struct WineFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var model: WineFormModel

    @State private var showingPhotoOptions = false
    @State private var showingCamera = false
    @State private var showingLibrary = false
    @State private var pickedItem: PhotosPickerItem?
    @State private var showingDiscardConfirm = false
    @State private var errorMessage: String?

    /// - Parameter wine: The wine to edit, or nil to add a new one.
    init(wine: Wine? = nil) {
        _model = State(initialValue: WineFormModel(wine: wine))
    }

    var body: some View {
        @Bindable var model = model
        Form {
            photoSection

            Section("Wine") {
                // Wine names are proper nouns in several languages. Autocorrect only gets in the way.
                TextField("Name", text: $model.draft.name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                TextField("Producer", text: $model.draft.producer)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                TextField("Vintage", text: $model.draft.vintage)
                    .keyboardType(.numberPad)
                Picker("Color", selection: $model.draft.color) {
                    ForEach(WineColor.allCases) { color in
                        Text(color.displayName).tag(color)
                    }
                }
                Picker("Style", selection: $model.draft.style) {
                    ForEach(WineStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                Picker("Sweetness", selection: $model.draft.sweetness) {
                    Text("Not Set").tag(WineSweetness?.none)
                    ForEach(WineSweetness.allCases) { sweetness in
                        Text(sweetness.displayName).tag(WineSweetness?.some(sweetness))
                    }
                }
                TextField("Region", text: $model.draft.region)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                TextField("Varietal", text: $model.draft.varietal)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
            }

            Section {
                Stepper(value: $model.draft.quantity, in: WineRecord.quantityRange) {
                    LabeledContent("Bottles", value: String(model.draft.quantity))
                }
                TextField("Location", text: $model.draft.location)
                TextField("Price per Bottle", text: $model.draft.price)
                    .keyboardType(.decimalPad)
                TextField("Drink From (Year)", text: $model.draft.drinkFrom)
                    .keyboardType(.numberPad)
                TextField("Drink By (Year)", text: $model.draft.drinkUntil)
                    .keyboardType(.numberPad)
                LabeledContent("Rating") {
                    RatingView(rating: model.draft.rating) { model.draft.rating = $0 }
                }
            } header: {
                Text("Cellar")
            } footer: {
                Text("Location is wherever you keep it: a rack, a bin, a shelf.")
            }

            Section("Notes") {
                TextEditor(text: $model.draft.notes)
                    .frame(minHeight: 100)
                    .accessibilityLabel("Notes")
            }
        }
        // Nothing typed during a scan survives it, so the form waits for the scan.
        .disabled(model.isScanning)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(model.isEditing ? "Edit Wine" : "Add Wine")
        .navigationBarTitleDisplayMode(.inline)
        // A swipe down can't throw away an edit; Cancel asks first.
        .interactiveDismissDisabled(model.hasChanges)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    if model.hasChanges { showingDiscardConfirm = true } else { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(!model.canSave)
            }
        }
        // Full screen: in a sheet the camera is letterboxed and its controls are cut off.
        .fullScreenCover(isPresented: $showingCamera) {
            ImagePicker(sourceType: .camera, onPick: attach)
                .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showingLibrary, selection: $pickedItem, matching: .images)
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await load(item) }
        }
        .confirmationDialog("Photo", isPresented: $showingPhotoOptions, titleVisibility: .hidden) {
            if ImagePicker.isCameraAvailable {
                Button("Take Photo") { showingCamera = true }
            }
            Button("Choose from Library") { showingLibrary = true }
            if model.displayedImage != nil {
                Button("Remove Photo", role: .destructive) { model.removePhoto() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Discard Changes?", isPresented: $showingDiscardConfirm, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive) { dismiss() }
            Button("Keep Editing", role: .cancel) {}
        }
        .alert("Check the Details", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .overlay {
            if model.isScanning {
                ProgressView("Reading label\u{2026}")
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .shadow(radius: 4)
            }
        }
    }

    private var photoSection: some View {
        Section {
            Button {
                showingPhotoOptions = true
            } label: {
                HStack {
                    Spacer()
                    if let image = model.displayedImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "camera")
                                .font(.system(size: 36))
                            Text("Add Photo")
                                .font(.subheadline)
                        }
                        .foregroundStyle(.secondary)
                        .frame(height: 120)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.displayedImage == nil ? "Add photo" : "Change photo")
        } header: {
            Text("Photo")
        } footer: {
            if model.canScanLabels {
                Text(model.isEditing
                     ? "A new photo of the label fills in any details that are blank."
                     : "Take a photo of the label to fill in the details.")
            } else {
                Text("Turn on AI features in Settings to fill in the details from a photo of the label.")
            }
        }
    }

    // MARK: Actions

    /// Runs only for a photo the user just took or chose, never when a picker is cancelled.
    private func attach(_ image: UIImage) {
        Task {
            do {
                try await model.attachPhoto(image)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            errorMessage = LabelScanError.imageUnreadable.localizedDescription
            return
        }
        attach(image)
    }

    private func save() {
        do {
            try model.save(in: modelContext)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
