import SwiftUI
import SwiftData

/// The cellar: every wine on record, searchable, filterable and sortable.
struct WineListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Wine.dateAdded, order: .reverse) private var wines: [Wine]

    @State private var query = CellarQuery()
    @State private var showingAddWine = false
    @State private var wineToDelete: Wine?
    @State private var errorMessage: String?

    private var visibleWines: [Wine] {
        query.apply(to: wines, record: \.record)
    }

    var body: some View {
        let visible = visibleWines
        List {
            if !wines.isEmpty {
                Picker("Showing", selection: $query.scope) {
                    ForEach(CellarQuery.Scope.allCases) { scope in
                        Text(scope.displayName).tag(scope)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

                if visible.isEmpty {
                    emptyResult
                        .frame(maxWidth: .infinity, minHeight: 280)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else {
                    Section {
                        ForEach(visible) { wine in
                            NavigationLink(value: wine) {
                                WineRowView(wine: wine)
                            }
                            .swipeActions(edge: .leading) { drinkAction(for: wine) }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                trailingActions(for: wine)
                            }
                        }
                    } footer: {
                        Text(CellarQuery.summary(of: visible.map(\.record)))
                    }
                }
            }
        }
        .overlay {
            if wines.isEmpty { emptyCellar }
        }
        .navigationTitle("Cellar")
        .searchable(text: $query.searchText, prompt: "Name, producer, region, notes")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { filterMenu }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAddWine = true
                } label: {
                    Label("Add Wine", systemImage: "plus")
                }
            }
        }
        .navigationDestination(for: Wine.self) { wine in
            WineDetailView(wine: wine)
        }
        .sheet(isPresented: $showingAddWine) {
            NavigationStack {
                WineFormView()
            }
        }
        .confirmationDialog(
            "Delete \u{201C}\(wineToDelete?.name ?? "")\u{201D}?",
            isPresented: Binding(get: { wineToDelete != nil }, set: { if !$0 { wineToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let wine = wineToDelete { delete(wine) }
            }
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

    // MARK: Empty states

    private var emptyCellar: some View {
        ContentUnavailableView {
            Label("Your Cellar Is Empty", systemImage: "wineglass")
        } description: {
            Text("Add the wines you own to keep track of them, and to get pairings from the sommelier.")
        } actions: {
            Button("Add a Wine") { showingAddWine = true }
                .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private var emptyResult: some View {
        if !query.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView.search(text: query.searchText)
        } else if query.hasActiveFilters {
            ContentUnavailableView {
                Label("No Matching Wines", systemImage: "line.3.horizontal.decrease.circle")
            } description: {
                Text("No wines here match the color and style you chose.")
            } actions: {
                Button("Clear Filters") { query.clearFilters() }
            }
        } else if query.scope == .finished {
            ContentUnavailableView {
                Label("No Finished Wines", systemImage: "archivebox")
            } description: {
                Text("A wine moves here when you drink its last bottle or archive it.")
            }
        } else {
            ContentUnavailableView {
                Label("Nothing in the Cellar", systemImage: "wineglass")
            } description: {
                Text("Every wine on record is finished.")
            } actions: {
                Button("Add a Wine") { showingAddWine = true }
            }
        }
    }

    // MARK: Filter and sort

    private var filterMenu: some View {
        Menu {
            Section("Sort By") {
                Picker("Sort By", selection: $query.sort) {
                    ForEach(CellarQuery.Sort.allCases) { sort in
                        Text(sort.displayName).tag(sort)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section("Show Only") {
                Picker("Color", selection: $query.color) {
                    Text("Any Color").tag(WineColor?.none)
                    ForEach(WineColor.allCases) { color in
                        Text(color.displayName).tag(WineColor?.some(color))
                    }
                }
                .pickerStyle(.menu)
                Picker("Style", selection: $query.style) {
                    Text("Any Style").tag(WineStyle?.none)
                    ForEach(WineStyle.allCases) { style in
                        Text(style.displayName).tag(WineStyle?.some(style))
                    }
                }
                .pickerStyle(.menu)
            }
            if query.hasActiveFilters {
                Button("Clear Filters", systemImage: "xmark.circle") { query.clearFilters() }
            }
        } label: {
            // Filled while a filter is hiding wines, so a short list is never a mystery.
            Label(query.hasActiveFilters ? "Filter and Sort, filters on" : "Filter and Sort",
                  systemImage: query.hasActiveFilters
                      ? "line.3.horizontal.decrease.circle.fill"
                      : "line.3.horizontal.decrease.circle")
        }
    }

    // MARK: Row actions

    @ViewBuilder
    private func drinkAction(for wine: Wine) -> some View {
        if !wine.isArchived, wine.quantity > 0 {
            Button {
                wine.change { $0.drinkBottle() }
                save("Your change couldn\u{2019}t be saved.")
            } label: {
                Label("Drank One", systemImage: "wineglass")
            }
            .tint(Color.accentColor)
        }
    }

    @ViewBuilder
    private func trailingActions(for wine: Wine) -> some View {
        Button(role: .destructive) {
            wineToDelete = wine
        } label: {
            Label("Delete", systemImage: "trash")
        }

        Button {
            wine.change { wine.isArchived ? $0.restore() : $0.archive() }
            save("Your change couldn\u{2019}t be saved.")
        } label: {
            if wine.isArchived {
                Label("Restore", systemImage: "arrow.uturn.backward")
            } else {
                Label("Archive", systemImage: "archivebox")
            }
        }
        .tint(.orange)
    }

    private func delete(_ wine: Wine) {
        wineToDelete = nil
        modelContext.delete(wine)
        save("The wine couldn\u{2019}t be deleted.")
    }

    private func save(_ failureMessage: String) {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            AppLog.error(.data, "A cellar change failed", error)
            errorMessage = "\(failureMessage) \(error.localizedDescription)"
        }
    }
}
