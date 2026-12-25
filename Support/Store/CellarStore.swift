import Foundation
import SwiftData
import SwiftUI

/// The one definition of the cellar's SwiftData store.
enum CellarStore {
    /// Every `@Model` type in the store. Must stay in step with the model files under `Models`.
    static let modelTypes: [any PersistentModel.Type] = [Wine.self, WinePhoto.self]

    static var schema: Schema { Schema(modelTypes) }

    /// UserDefaults key for the opt-in iCloud sync preference (off by default). Read at launch to
    /// pick the store configuration; also bound by the Settings toggle.
    static let iCloudSyncKey = "icloud.sync.enabled"

    /// The iCloud container the store mirrors to. Must match the app's entitlements.
    static let cloudContainerIdentifier = "iCloud.xyz.grovehouse.grovewinecellar"

    /// The configuration the app opens the store with.
    ///
    /// `cloudKitDatabase` is always stated. Its default is `.automatic`, which turns sync on for
    /// any build that carries the iCloud entitlement, whatever the user chose.
    static func configuration(cloudKit: Bool) -> ModelConfiguration {
        ModelConfiguration(schema: schema,
                           cloudKitDatabase: cloudKit ? .private(cloudContainerIdentifier) : .none)
    }

    /// The on-disk store, synced or local according to the user's preference.
    static func open(wantsCloud: Bool) throws -> OpenedStore<ModelContainer> {
        // The store lives in Application Support, which doesn't exist on a fresh install. Opening
        // the store there anyway works, but only through an error-and-recover path that fills the
        // log with failures on every first launch.
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory,
                                                 withIntermediateDirectories: true)
        return try OpenedStore.open(wantsCloud: wantsCloud) { cloudKit in
            try ModelContainer(for: schema, configurations: configuration(cloudKit: cloudKit))
        }
    }

    /// An empty store that lives in memory and never syncs, for tests and previews.
    static func inMemory() throws -> ModelContainer {
        try ModelContainer(for: schema,
                           configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true,
                                                              cloudKitDatabase: .none))
    }
}

/// How the store came up at launch. The sync preference is read once, when the store is created,
/// so this holds for the whole run, whatever the preference says later.
enum CloudStoreState: Equatable {
    /// Sync was off at launch.
    case local
    /// The store syncs through iCloud (CloudKit).
    case cloudKit
    /// Sync was on, but the CloudKit store couldn't be created, so the store is local.
    case fellBack(CloudStoreFailure)

    var isCloudKit: Bool { self == .cloudKit }
}

/// Why the iCloud (CloudKit) store couldn't be created when the user asked for sync, in the two
/// forms the app shows it.
struct CloudStoreFailure: Equatable {
    /// The error's own description. The app doesn't control that text and it isn't vetted for
    /// personal data, so only Settings shows it, on this device.
    let deviceOnlyDescription: String

    /// Domain and code, from `AppLog.bounded`: the only form the log carries.
    let boundedDescription: String

    init(_ error: any Error) {
        deviceOnlyDescription = String(describing: error)
        boundedDescription = AppLog.bounded(error)
    }
}

/// The store as it came up at launch, and how it came up.
struct OpenedStore<Store> {
    let store: Store
    let state: CloudStoreState

    /// Opens the store with CloudKit when the user asked for sync, and falls back to a local store
    /// when the CloudKit store can't be created.
    ///
    /// - Parameter open: Creates the store, with CloudKit when its argument is true.
    /// - Throws: The local store's error, when no store can be opened.
    static func open(wantsCloud: Bool, using open: (_ cloudKit: Bool) throws -> Store) throws -> OpenedStore {
        guard wantsCloud else { return OpenedStore(store: try open(false), state: .local) }
        do {
            return OpenedStore(store: try open(true), state: .cloudKit)
        } catch {
            let failure = CloudStoreFailure(error)
            AppLog.error(.data, "iCloud (CloudKit) store unavailable, using the local store: \(failure.boundedDescription)")
            return OpenedStore(store: try open(false), state: .fellBack(failure))
        }
    }
}

extension EnvironmentValues {
    /// How the store came up at launch, for Settings to report.
    @Entry var cloudStoreState: CloudStoreState = .local
}
