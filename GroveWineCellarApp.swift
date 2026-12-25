import SwiftUI
import SwiftData

@main
struct GroveWineCellarApp: App {
    /// The cellar's store and how it came up, or the reason it couldn't be opened at all.
    private let store: Result<OpenedStore<ModelContainer>, Error>

    init() {
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--initialize-cloudkit-schema") {
            CloudKitSchemaInitializer.runAndExit()
        }
#endif
        // Created at launch, so a key left in UserDefaults by an earlier build is moved into the
        // Keychain straight away and not whenever Settings is first opened.
        _ = AISettings.shared

#if DEBUG
        // UI tests start from an empty cellar that is never written to disk.
        if ProcessInfo.processInfo.arguments.contains("--in-memory-store") {
            store = Result { OpenedStore(store: try CellarStore.inMemory(), state: .local) }
            return
        }
#endif

        // The store configuration is fixed when it's created here, so toggling the sync preference
        // only takes effect on the next launch.
        let wantsCloud = UserDefaults.standard.bool(forKey: CellarStore.iCloudSyncKey)
        store = Result { try CellarStore.open(wantsCloud: wantsCloud) }
        if case .failure(let error) = store {
            AppLog.error(.data, "The cellar's store couldn't be opened", error)
        }
    }

    var body: some Scene {
        WindowGroup {
            switch store {
            case .success(let opened):
                ContentView()
                    .environment(\.cloudStoreState, opened.state)
                    .modelContainer(opened.store)
            case .failure(let error):
                StoreUnavailableView(error: error)
            }
        }
    }
}

/// Shown in place of the app when the store can't be opened, so the cause is on screen and the
/// user's data is left untouched, where a crash at launch would explain nothing.
private struct StoreUnavailableView: View {
    let error: Error

    var body: some View {
        ContentUnavailableView {
            Label("Your Cellar Couldn\u{2019}t Be Opened", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Nothing has been deleted. Restart your device and open the app again. If this keeps happening, make sure there is free storage space.")
        } actions: {
            Text(String(describing: error))
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        .padding()
    }
}
