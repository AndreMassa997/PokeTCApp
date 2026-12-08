//
//  ListView.swift
//  TCAApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import SwiftUI
import ComposableArchitecture

struct ListView: View {
    let store: StoreOf<PokemonListFeature>
    
    var items: [GridItem] {
        Array(repeating: .init(.adaptive(minimum: 120)), count: 2)
    }
    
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
                    ScrollView {
                        LazyVGrid(columns: items, spacing: 20) {
                            ForEach(store.pokemons){ value in
                                NavigationLink{
                                    
                                } label: {
                                    PokemonCell(pokemon: value)
                                }
                            }
                        }
                        .padding(EdgeInsets(top: 10, leading: 20, bottom: 20, trailing: 20))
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

#Preview("Real data") {
    ListView(
        store: Store(
            initialState: PokemonListFeature.State()
        ) {
            PokemonListFeature()
        }
    )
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
    ListView(
        store: Store(
            initialState: PokemonListFeature.State(
                pokemons: pokemons.map { id, name in
                    PokemonModel(
                        id: id,
                        name: name,
                        height: 0,
                        weight: 0,
                        abilities: [],
                        sprites: nil,
                        stats: nil,
                        types: nil
                    )
                }
            )
        ) {
            PokemonListFeature()
        } withDependencies: {
            // Since pokemons is non-empty, .task won't overwrite it; pull-to-refresh will return these items
            $0.listClient.fetchList = { _ in
                [pokemons[1]!, pokemons[2]!].enumerated().map { index, name in
                    PokemonModel(
                        id: index,
                        name: name,
                        height: 0,
                        weight: 0,
                        abilities: [],
                        sprites: nil,
                        stats: nil,
                        types: nil
                    )
                }
            }
        }
    )
}

#Preview("Live Fetch (Mocked)") {
    ListView(
        store: Store(initialState: PokemonListFeature.State()) {
            PokemonListFeature()
        } withDependencies: {
            // Starts empty so .task triggers fetchList automatically when the preview opens
            $0.listClient.fetchList = { _ in
                try await Task.sleep(for: .milliseconds(400))
                let baseURL = "https://pokeapi.co/api/v2/"
                return [1: "bulbasaur",
                 2: "ivysaur",
                 3: "venusaur"
                ].map { id,name in
                    PokemonModel(
                        id: id,
                        name: name,
                        height: 0,
                        weight: 0,
                        abilities: [],
                        sprites: nil,
                        stats: nil,
                        types: nil
                    )
                }
            }
        }
    )
}

#Preview("Loading") {
    ListView(
        store: Store(
            initialState: PokemonListFeature.State(isLoading: true)
        ) {
            PokemonListFeature()
        } withDependencies: {
            $0.listClient.fetchList = { _ in
                try await Task.sleep(for: .seconds(60))
                return []
            }
        }
    )
}

#Preview("Error State") {
    ListView(
        store: Store(
            initialState: PokemonListFeature.State(
                errorMessage: "Unable to load Pokémon list."
            )
        ) {
            PokemonListFeature()
        } withDependencies: {
            $0.listClient.fetchList = { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
    )
}
