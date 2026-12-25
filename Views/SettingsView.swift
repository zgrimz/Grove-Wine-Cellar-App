import SwiftUI
import SwiftData
import CoreTransferable
import UniformTypeIdentifiers

/// App settings: iCloud sync, the optional AI features, export, and about.
struct SettingsView: View {
    @Bindable private var settings = AISettings.shared

    @Environment(\.cloudStoreState) private var cloudStoreState
    @AppStorage(CellarStore.iCloudSyncKey) private var iCloudSyncEnabled = false
    @Query(sort: \Wine.dateAdded, order: .reverse) private var wines: [Wine]

    @State private var showingAIConsent = false
    @State private var showingCredentialDeleteConfirm = false

    /// Progress of the "which models can this key use?" lookup.
    @State private var modelRefresh: ModelRefreshState = .idle

    private enum ModelRefreshState: Equatable {
        case idle, loading, failed(String), loaded(Int)
    }

    var body: some View {
        Form {
            iCloudSection
            aiFeaturesSection
            aiConfigurationSections
            credentialsSection
            exportSection
            aboutSection
        }
        .navigationTitle("Settings")
        // Keyed so it re-runs when AI is switched on, the provider changes, or the key field
        // goes between empty and non-empty, not on every keystroke. Pick a provider, paste a
        // key, and the real model list arrives behind the picker.
        .task(id: "\(settings.isEnabled)|\(settings.provider.rawValue)|\(settings.hasAPIKey)") {
            guard settings.isEnabled else { return }
            await refreshModels(force: false)
            adoptPreferredModels()
        }
        .alert("Turn On AI Features?", isPresented: $showingAIConsent) {
            Button("Turn On") {
                settings.isEnabled = true
                UserDefaults.standard.set(Date(), forKey: AISettings.disclosureAcknowledgedDateKey)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("AI features send your data to your chosen provider (Anthropic or OpenAI) using your own API key: the label photos you scan, and for pairings the wines in your cellar with your notes on them. Your provider\u{2019}s terms apply.\n\nEntering a key or switching providers may send that provider\u{2019}s key to load available models. Grove Wine Cellar never receives any of it.")
        }
        .confirmationDialog("Delete API Keys?", isPresented: $showingCredentialDeleteConfirm,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                settings.deleteAllCredentials()
                modelRefresh = .idle
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deletes \(credentialDeleteSubject) from this device and resets your model choices. To revoke these keys, delete them in your provider account too.")
        }
    }

    // MARK: iCloud

    /// Whether this device is signed in to iCloud (needed for sync to actually move data).
    private var signedInToICloud: Bool { FileManager.default.ubiquityIdentityToken != nil }

    private var syncStatus: (text: String, icon: String, color: Color) {
        if !cloudStoreState.isCloudKit {
            return ("Local only", "icloud.slash", .secondary)
        } else if !signedInToICloud {
            return ("Not signed in to iCloud", "exclamationmark.icloud", .orange)
        } else {
            return ("Syncing via iCloud", "checkmark.icloud", .green)
        }
    }

    private var iCloudSection: some View {
        Section {
            Toggle("Sync with iCloud", isOn: $iCloudSyncEnabled)
            LabeledContent("Status") {
                Label(syncStatus.text, systemImage: syncStatus.icon)
                    .foregroundStyle(syncStatus.color)
                    .labelStyle(.titleAndIcon)
            }
            // The store is opened once, at launch, so the switch takes effect on the next one.
            if iCloudSyncEnabled != cloudStoreState.isCloudKit, !didFallBack {
                Label("Restart the app to apply this change.", systemImage: "arrow.clockwise")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            if case .fellBack(let failure) = cloudStoreState {
                DisclosureGroup("Sync Couldn\u{2019}t Start") {
                    Text("iCloud sync is on, but the synced store couldn\u{2019}t be opened, so your cellar is being kept on this device only. Check that this device is signed in to iCloud, then restart the app.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(failure.deviceOnlyDescription)
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        } header: {
            Text("iCloud Sync")
        } footer: {
            Text("Sync your wines and their photos across devices using the same iCloud account. Restart the app to apply changes. Turning sync off keeps existing iCloud data. AI settings stay on this device.")
        }
    }

    private var didFallBack: Bool {
        if case .fellBack = cloudStoreState { return true }
        return false
    }

    // MARK: Export

    private var exportSection: some View {
        Section {
            // A note in place of the button, because a disabled row still reads as tappable.
            if wines.isEmpty {
                Text("Your cellar has no wines to export yet.")
                    .foregroundStyle(.secondary)
            } else {
                ShareLink(item: CellarCSVFile(records: wines.map(\.record)),
                          preview: SharePreview(CellarExport.fileName)) {
                    Label("Export Cellar as CSV", systemImage: "square.and.arrow.up")
                }
            }
        } header: {
            Text("Export")
        } footer: {
            Text("A spreadsheet of every wine on record, finished ones included. Photos aren\u{2019}t exported.")
        }
    }

    // MARK: Sections

    private var aiFeaturesSection: some View {
        Section {
            Toggle("Enable AI Features", isOn: aiEnableBinding)
        } header: {
            Text("AI Features")
        } footer: {
            Text("Read wine labels from a photo and get pairings from your cellar with your chosen AI provider, using your own API key. Turning AI off keeps your keys and model choices.")
        }
    }

    /// Provider, key, and model pickers: everything that only means anything while AI is on.
    @ViewBuilder
    private var aiConfigurationSections: some View {
        if settings.isEnabled {
            Section {
                Picker("Provider", selection: $settings.provider) {
                    ForEach(AIProvider.allCases) { Text($0.displayName).tag($0) }
                }
                SecureField(settings.provider.keyFieldLabel, text: $settings.apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await refreshModels(force: true) } }
                if settings.hasAPIKey {
                    Button { Task { await refreshModels(force: true) } } label: {
                        HStack {
                            Label("Refresh Models", systemImage: "arrow.clockwise")
                            if modelRefresh == .loading {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(modelRefresh == .loading)
                    switch modelRefresh {
                    case .failed(let message):
                        Label(message, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    case .loaded(let count):
                        Text("\(count) model\(count == 1 ? "" : "s") available with this key.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    case .idle, .loading:
                        EmptyView()
                    }
                } else {
                    Label("Enter your API key to continue.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Provider")
            } footer: {
                Text("Get an API key at \(settings.provider.apiKeyPageAddress). Keys are stored in this device’s Keychain and sent only to their provider. Your provider’s terms and limits apply.")
            }

            Section {
                AIModelPicker(title: "Model", provider: settings.provider,
                              selection: $settings.scanningModelID)
                if settings.hasAPIKey, !settings.hasScanningModel {
                    Label("Choose a model to start scanning labels.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Label Scanning")
            } footer: {
                Text("Fills in a wine’s details from a photo of its label, for you to review. Label photos are sent to \(settings.provider.displayName).")
            }

            Section {
                AIModelPicker(title: "Model", provider: settings.provider,
                              selection: $settings.pairingModelID)
                if settings.hasAPIKey, !settings.hasPairingModel {
                    Label("Choose a model to get pairings.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Wine Pairing")
            } footer: {
                Text("The sommelier picks a wine from your cellar for a dish or an occasion. Your cellar is sent to \(settings.provider.displayName). It can use a different model than scanning, and a more capable one helps here.")
            }
        }
    }

    /// Deletion for the keys, kept outside the `isEnabled` block on purpose: it has to stay
    /// reachable once AI is switched off, which is exactly when a user goes looking for it and
    /// when the rest of the AI configuration disappears.
    @ViewBuilder
    private var credentialsSection: some View {
        if settings.hasAnyStoredKey {
            Section {
                Button(role: .destructive) {
                    showingCredentialDeleteConfirm = true
                } label: {
                    Label("Delete API Keys", systemImage: "key.slash")
                }
            } footer: {
                Text(credentialDeleteFooter)
            }
        }
    }

    /// The published copy of `docs/privacy-policy.md`. App Store Connect lists the policy too, so
    /// a new address needs changing there as well.
    private static let privacyPolicyURL =
        URL(string: "https://github.com/zgrimz/Grove-Wine-Cellar-App/blob/main/docs/privacy-policy.md")!

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("Version", value: Self.appVersion)
            Link(destination: Self.privacyPolicyURL) {
                LabeledContent("Privacy Policy") {
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.weight(.semibold))
                }
            }
        }
    }

    private static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }

    // MARK: Behaviour

    /// "your Anthropic key" / "your Anthropic and OpenAI keys": the dialog names what will
    /// actually go, because keys are stored per provider and the user may have more on the device
    /// than the picker is showing.
    private var credentialDeleteSubject: String {
        let names = settings.storedKeyProviders.map(\.displayName)
        switch names.count {
        case 0: return "your stored keys"
        case 1: return "your \(names[0]) key"
        case 2: return "your \(names[0]) and \(names[1]) keys"
        default: return "all of your keys"
        }
    }

    private var credentialDeleteFooter: String {
        let stored = settings.storedKeyProviders.count == 1
            ? "1 key saved on this device."
            : "\(settings.storedKeyProviders.count) keys saved on this device."
        return "\(stored) Deleting them also resets your model choices."
    }

    /// The Enable AI Features switch, gated: flipping it on presents the disclosure alert, and
    /// nothing is enabled until "Turn On" is tapped. No user data goes to an AI provider before
    /// that. Turning off stays immediate.
    private var aiEnableBinding: Binding<Bool> {
        Binding(
            get: { settings.isEnabled },
            set: { newValue in
                if newValue { showingAIConsent = true } else { settings.isEnabled = false }
            }
        )
    }

    /// Ask the provider which models this key can actually use. Failure is never fatal: the
    /// picker keeps whatever it was already showing, so a refresh that can't reach the network
    /// leaves the user no worse off than before.
    private func refreshModels(force: Bool) async {
        let provider = settings.provider
        let key = settings.trimmedKey
        guard !key.isEmpty else {
            modelRefresh = .idle
            return
        }
        guard force || !AIModelCatalog.hasFetchedModels(for: provider) else { return }

        modelRefresh = .loading
        do {
            let models = try await AIModelCatalog.refresh(provider: provider, apiKey: key)
            modelRefresh = .loaded(models.count)
            adoptPreferredModels()
        } catch let error as AIClient.CallError {
            modelRefresh = .failed(error.summary(provider: provider))
        } catch {
            modelRefresh = .failed(error.localizedDescription)
        }
    }

    /// Choose a model for the current provider when the user hasn't, ranking whatever that
    /// provider actually returned. Never overrides an existing choice, including one typed into
    /// the model ID field, so this only ever fills a blank.
    private func adoptPreferredModels() {
        let models = AIModelCatalog.models(for: settings.provider)
        guard !models.isEmpty else { return }
        if settings.scanningModelID.isEmpty,
           let pick = AIModelCatalog.preferred(from: models, for: .labelScanning) {
            settings.scanningModelID = pick
        }
        if settings.pairingModelID.isEmpty,
           let pick = AIModelCatalog.preferred(from: models, for: .pairing) {
            settings.pairingModelID = pick
        }
    }
}

/// A model picker plus a free-text escape hatch.
///
/// The currently-selected id always gets a row. SwiftUI renders a blank selection, with no
/// warning at all, whenever the binding matches no child's tag, and between fetched lists that
/// vary by key and ids typed in by hand, a selection outside the visible list is routine here.
private struct AIModelPicker: View {
    let title: String
    let provider: AIProvider
    @Binding var selection: String

    private var rows: [AIModelInfo] {
        var models = AIModelCatalog.models(for: provider)
        if !selection.isEmpty, !models.contains(where: { $0.id == selection }) {
            models.insert(AIModelInfo(id: selection, displayName: selection), at: 0)
        }
        return models
    }

    var body: some View {
        if rows.isEmpty {
            // No list and no selection: say so rather than rendering an empty Picker, which
            // SwiftUI draws as a blank row with no explanation.
            LabeledContent(title) {
                Text("Add a key to load models").foregroundStyle(.secondary)
            }
        } else {
            Picker(title, selection: $selection) {
                ForEach(rows) { Text($0.displayName).tag($0.id) }
            }
        }
        DisclosureGroup("Enter Model ID") {
            TextField("Model ID", text: $selection)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.footnote.monospaced())
        }
    }
}

/// The cellar as a file the share sheet can hand to Files, Mail or a spreadsheet app.
struct CellarCSVFile: Transferable {
    let records: [WineRecord]

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { file in
            CellarExport.fileData(file.records)
        }
        .suggestedFileName(CellarExport.fileName)
    }
}
