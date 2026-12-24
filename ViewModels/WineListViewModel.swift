import SwiftUI
import Combine
import Foundation

@MainActor
class WineListViewModel: ObservableObject {
    @Published var wines: [Wine] = []
    @Published var searchText = ""
    @Published var selectedColor: WineColor?
    @Published var selectedStyle: WineStyle?
    @Published var showArchived = false
    /// Set when something the user asked for didn't happen. The list shows it in an alert.
    @Published var errorMessage: String?

    private let repository: WineRepository

    init(repository: WineRepository) {
        self.repository = repository
        Task {
            await loadWines()
        }
    }

    var filteredWines: [Wine] {
        wines.filter { wine in
            let matchesSearch = searchText.isEmpty ||
                wine.name.localizedCaseInsensitiveContains(searchText) ||
                wine.producer?.localizedCaseInsensitiveContains(searchText) == true ||
                wine.region?.localizedCaseInsensitiveContains(searchText) == true ||
                wine.varietal?.localizedCaseInsensitiveContains(searchText) == true ||
                wine.notes?.localizedCaseInsensitiveContains(searchText) == true ||
                (wine.vintage != nil && String(wine.vintage!).contains(searchText))
            let matchesColor = selectedColor == nil || wine.color == selectedColor
            let matchesStyle = selectedStyle == nil || wine.style == selectedStyle
            let matchesArchiveState = wine.isArchived == showArchived
            return matchesSearch && matchesColor && matchesStyle && matchesArchiveState
        }
    }

    func loadWines() async {
        do {
            wines = try repository.fetchWines(includeArchived: true)
        } catch {
            report("Your wines couldn't be loaded.", error)
        }
    }

    func deleteWine(_ wine: Wine) {
        Task {
            do {
                try repository.deleteWine(id: wine.id)
            } catch {
                report("\(wine.name) couldn't be deleted.", error)
            }
            await loadWines()
        }
    }

    /// Save a changed wine. One marked for deletion is deleted instead: the detail screen sends
    /// its Delete through here.
    func updateWine(_ wine: Wine) async {
        do {
            try repository.saveWine(wine)
        } catch {
            report("Your changes to \(wine.name) couldn't be saved.", error)
        }
        await loadWines()
    }

    func addWine(_ wine: Wine) async {
        do {
            try repository.saveWine(wine)
        } catch {
            report("\(wine.name) couldn't be saved.", error)
        }
        await loadWines()
    }

    func toggleArchived(_ wine: Wine) {
        Task {
            var updatedWine = wine
            updatedWine.isArchived.toggle()
            await updateWine(updatedWine)
        }
    }

    private func report(_ message: String, _ error: Error) {
        // The message names the wine, so it goes to the user and not to the log.
        AppLog.error(.data, "A cellar change failed", error)
        errorMessage = "\(message) \(error.localizedDescription)"
    }
}
