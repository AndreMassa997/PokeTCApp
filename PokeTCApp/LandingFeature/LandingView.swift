//
//  LandingView.swift
//  TCAApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import SwiftUI
import ComposableArchitecture

struct LandingView: View {
    let store: StoreOf<PokemonLandingFeature>
    
    var body: some View {
        NavigationStack {
            ZStack {
                if store.isLoading && store.pokemons.isEmpty {
                    ProgressView("Loading Pokémons...")
                } else if let errorMessage = store.errorMessage, store.pokemons.isEmpty {
                    ContentUnavailableView {
                        Label(
                            "Couldn't Load List",
                            systemImage: "wifi.exclamationmark"
                        )
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Retry") {
                            store.send(.refreshTapped)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    List(store.pokemons) { item in
                        HStack {
                            Text(item.displayName)
                                .font(.headline)
                            Spacer()
                            Text("#\(item.id)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .refreshable {
                        await store.send(.refreshTapped).finish()
                    }
                }
            }
            .navigationTitle("Pokédex")
            .task {
                await store.send(.task).finish()
            }
        }
    }
}


#Preview("Loaded List") {
    let baseURL = "https://pokeapi.co/api/v2/"
    let pokemons: [Int: String] = [
        1: "bulbasaur",
        2: "ivysaur",
        3: "venusaur",
        4: "charmander",
        5: "charmeleon",
        6: "charizard",
        7: "squirtle",
        8: "wartortle",
        9: "blastoise"
    ]
    LandingView(
        store: Store(
            initialState: PokemonLandingFeature.State(
                pokemons: pokemons.map { id, name in
                    PokemonSummary(
                        name: name,
                        url: URL(string: "\(baseURL)/\(name)")!,
                        id: id
                    )
                }
            )
        ) {
            PokemonLandingFeature()
        } withDependencies: {
            // Since pokemons is non-empty, .task won't overwrite it; pull-to-refresh will return these items
            $0.pokemonClient.fetchList = { _ in
                [pokemons[1]!, pokemons[2]!].enumerated().map { index, name in
                    PokemonSummary(
                        name: name,
                        url: URL(string: "\(baseURL)/\(name)")!,
                        id: index
                    )
                }
            }
        }
    )
}

#Preview("Live Fetch (Mocked)") {
    LandingView(
        store: Store(initialState: PokemonLandingFeature.State()) {
            PokemonLandingFeature()
        } withDependencies: {
            // Starts empty so .task triggers fetchList automatically when the preview opens
            $0.pokemonClient.fetchList = { _ in
                try await Task.sleep(for: .milliseconds(400))
                let baseURL = "https://pokeapi.co/api/v2/"
                return [1: "bulbasaur",
                 2: "ivysaur",
                 3: "venusaur"
                ].map { id, name in
                    PokemonSummary(
                        name: name,
                        url: URL(string: "\(baseURL)/\(name)")!,
                        id: id
                    )
                }
            }
        }
    )
}

#Preview("Loading") {
    LandingView(
        store: Store(
            initialState: PokemonLandingFeature.State(isLoading: true)
        ) {
            PokemonLandingFeature()
        } withDependencies: {
            $0.pokemonClient.fetchList = { _ in
                try await Task.sleep(for: .seconds(60))
                return []
            }
        }
    )
}

#Preview("Error State") {
    LandingView(
        store: Store(
            initialState: PokemonLandingFeature.State(
                errorMessage: "Unable to load Pokémon list."
            )
        ) {
            PokemonLandingFeature()
        } withDependencies: {
            $0.pokemonClient.fetchList = { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
    )
}
