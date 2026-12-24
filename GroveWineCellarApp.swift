import SwiftUI
import CoreData
import Foundation

@main
struct GroveWineCellarApp: App {
    let persistenceController = PersistenceController.shared

    init() {
        // Created at launch, so a key left in UserDefaults by an earlier build is moved into the
        // Keychain straight away and not whenever Settings is first opened.
        _ = AISettings.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView(
                repository: WineRepository(
                    context: persistenceController.container.viewContext
                )
            )
            .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
