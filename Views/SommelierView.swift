import SwiftUI
import SwiftData

/// The sommelier: ask for a wine from the cellar to suit a dish or an occasion.
struct SommelierView: View {
    /// Takes the user to Settings, where the AI features are turned on.
    let openSettings: () -> Void

    @Query private var wines: [Wine]
    @State private var model = SommelierViewModel()

    var body: some View {
        Group {
            if !AISettings.shared.canPair {
                notSetUp
            } else if let recommendation = model.recommendation {
                result(recommendation)
            } else {
                askForm
            }
        }
        .navigationTitle("Sommelier")
        .navigationDestination(for: Wine.self) { wine in
            WineDetailView(wine: wine)
        }
    }

    // MARK: Not set up

    private var notSetUp: some View {
        ContentUnavailableView {
            Label("Set Up the Sommelier", systemImage: "sparkles")
        } description: {
            Text("The sommelier picks a wine from your cellar for a dish or an occasion. It uses an AI provider of your choice, with your own API key.")
        } actions: {
            Button("Open Settings", action: openSettings)
                .buttonStyle(.borderedProminent)
        }
    }

    // MARK: Asking

    private var askForm: some View {
        @Bindable var model = model
        return Form {
            Section {
                Picker("Pairing For", selection: $model.pairingType) {
                    Text("Food").tag(PairingType.food)
                    Text("An Occasion").tag(PairingType.occasion)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                TextField(model.pairingType == .food ? "Roast lamb with rosemary" : "A summer picnic",
                          text: $model.input, axis: .vertical)
                    .lineLimit(1...4)
            } header: {
                Text(model.pairingType == .food ? "What Are You Having?" : "What\u{2019}s the Occasion?")
            }

            Section {
                Picker("Wine Color", selection: $model.preferredColor) {
                    Text("Any").tag(WineColor?.none)
                    ForEach(WineColor.allCases) { color in
                        Text(color.displayName).tag(WineColor?.some(color))
                    }
                }
            } footer: {
                Text("The sommelier chooses from wines in your cellar with a bottle left.")
            }

            Section {
                Button {
                    Task { await model.ask(inventory: wines.map(\.record)) }
                } label: {
                    Label("Get Recommendation", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canAsk)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                if let message = model.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .padding(.top, 8)
                }
            }
        }
        .disabled(model.isLoading)
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if model.isLoading {
                ProgressView("Choosing a wine\u{2026}")
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .shadow(radius: 4)
            }
        }
    }

    // MARK: Result

    private func result(_ recommendation: WineRecommendation) -> some View {
        let matched = wines.first { $0.uuid == model.matchedWineID }
        return List {
            if let query = model.answeredQuery {
                Section("You Asked For") {
                    Text(query)
                }
            }

            Section("Recommended Wine") {
                if let matched {
                    NavigationLink(value: matched) {
                        WineRowView(wine: matched)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(recommendation.recommendation)
                            .font(.headline)
                        if let producer = recommendation.recommendedWine.producer {
                            Text(producer)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Confidence") {
                HStack {
                    ProgressView(value: Double(recommendation.pairingConfidence), total: 10)
                        .tint(Self.confidenceTint(recommendation.pairingConfidence))
                    Text("\(recommendation.pairingConfidence)/10")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Confidence")
                .accessibilityValue("\(recommendation.pairingConfidence) out of 10")
            }

            if !recommendation.whyThisPair.isEmpty {
                Section("Why This Pairing Works") {
                    ForEach(Array(recommendation.whyThisPair.enumerated()), id: \.offset) { _, reason in
                        Label(reason, systemImage: "checkmark.circle")
                    }
                }
            }

            if let better = recommendation.betterPairingRecommendation {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(better.wine)
                            .font(.headline)
                        Text(better.explanation)
                    }
                } header: {
                    Text("Would Suit Better")
                } footer: {
                    Text("Not in your cellar. Something to look for next time.")
                }
            }

            Section {
                Button("New Pairing") { model.reset() }
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private static func confidenceTint(_ confidence: Int) -> Color {
        if confidence >= 8 { return .green }
        if confidence >= 6 { return .orange }
        return .red
    }
}
