import SwiftUI

/// The app's three tabs: the cellar, the sommelier, and settings.
struct ContentView: View {
    @State private var selection: Tab = .cellar

    enum Tab: Hashable {
        case cellar
        case sommelier
        case settings
    }

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                WineListView()
            }
            .tabItem { Label("Cellar", systemImage: "wineglass") }
            .tag(Tab.cellar)

            NavigationStack {
                SommelierView(openSettings: { selection = .settings })
            }
            .tabItem { Label("Sommelier", systemImage: "sparkles") }
            .tag(Tab.sommelier)

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Settings", systemImage: "gear") }
            .tag(Tab.settings)
        }
    }
}
