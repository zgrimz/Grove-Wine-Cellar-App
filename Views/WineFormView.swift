import SwiftUI
import UIKit
import Foundation

struct WineFormView: View {
    @Environment(\.dismiss) private var dismiss
    // A StateObject, so the form's contents survive the parent view being rebuilt.
    @StateObject private var viewModel: WineFormViewModel
    @State private var showingImageOptions = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var showingSweetnessSelection = false

    init(onSave: @escaping (Wine) async -> Void, wine: Wine? = nil) {
        _viewModel = StateObject(wrappedValue: WineFormViewModel(onSave: onSave, wine: wine))
    }

    var body: some View {
        Form {
            Section {
                Button {
                    showingImageOptions = true
                } label: {
                    HStack {
                        Spacer()
                        if let image = viewModel.image {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 200)
                        } else {
                            Image(systemName: "camera")
                                .font(.system(size: 40))
                                .foregroundColor(.gray)
                                .frame(height: 200)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(viewModel.image == nil ? "Add photo" : "Change photo")
            } header: {
                Text("Photo")
            } footer: {
                if viewModel.canScanLabels {
                    Text(viewModel.isEditMode
                         ? "A new photo of the label fills in any details that are blank."
                         : "Take a photo of the label to fill in the details.")
                } else {
                    Text("Turn on AI features in Settings to fill in the details from a photo of the label.")
                }
            }

            Section(header: Text("Wine Details")) {
                TextField("Name", text: $viewModel.name)
                Picker("Color", selection: $viewModel.color) {
                    ForEach(WineColor.allCases, id: \.self) { color in
                        Text(color.rawValue).tag(color)
                    }
                }
                Picker("Style", selection: $viewModel.style) {
                    ForEach(WineStyle.allCases, id: \.self) { style in
                        Text(style.rawValue).tag(style)
                    }
                }

                Button(action: {
                    showingSweetnessSelection = true
                }) {
                    HStack {
                        Text("Sweetness")
                        Spacer()
                        Text(sweetnessDisplayText)
                            .foregroundColor(.gray)
                    }
                }
            }

            Section(header: Text("Additional Details")) {
                TextField("Producer", text: $viewModel.producer)
                TextField("Vintage", text: $viewModel.vintage)
                    .keyboardType(.numberPad)
                TextField("Region", text: $viewModel.region)
                TextField("Varietal", text: $viewModel.varietal)
            }

            Section(header: Text("Notes")) {
                TextEditor(text: $viewModel.notes)
                    .frame(minHeight: 100)
            }
        }
        // Nothing typed during a scan survives it, so the form waits for the scan.
        .disabled(viewModel.isProcessing)
        .navigationTitle(viewModel.isEditMode ? "Edit Wine" : "Add Wine")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    save()
                }
                .disabled(!viewModel.canSave)
            }
        }
        // Full screen: in a sheet the camera is letterboxed and its controls are cut off.
        .fullScreenCover(isPresented: $viewModel.showingCamera) {
            ImagePicker(sourceType: .camera, onPick: photoPicked)
                .ignoresSafeArea()
        }
        .sheet(isPresented: $viewModel.showingImagePicker) {
            ImagePicker(sourceType: .photoLibrary, onPick: photoPicked)
        }
        .sheet(isPresented: $showingSweetnessSelection) {
            SweetnessSelectionView(selectedSweetness: $viewModel.sweetness)
        }
        .confirmationDialog("Photo", isPresented: $showingImageOptions, titleVisibility: .hidden) {
            if ImagePicker.isCameraAvailable {
                Button("Take Photo") {
                    viewModel.showingCamera = true
                }
            }
            Button("Choose from Library") {
                viewModel.showingImagePicker = true
            }
            if viewModel.image != nil {
                Button("Remove Photo", role: .destructive) {
                    viewModel.image = nil
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Error", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .overlay {
            if viewModel.isProcessing {
                ProgressView("Reading label…")
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .shadow(radius: 4)
            }
        }
    }

    private var sweetnessDisplayText: String {
        if viewModel.sweetness.isEmpty {
            return "None"
        }
        return viewModel.sweetness
            .map { $0.rawValue }
            .sorted()
            .joined(separator: ", ")
    }

    /// Runs only for a photo the user just took or chose, never when a picker is cancelled.
    private func photoPicked(_ image: UIImage) {
        viewModel.image = image
        Task {
            do {
                try await viewModel.scanLabel(in: image)
            } catch {
                // The photo is attached either way. Only the reading failed.
                errorMessage = error.localizedDescription
                showingError = true
            }
        }
    }

    private func save() {
        Task {
            do {
                try await viewModel.save()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showingError = true
            }
        }
    }
}
