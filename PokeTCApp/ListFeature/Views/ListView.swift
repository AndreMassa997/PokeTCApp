//
//  ListView.swift
//  PokeTCApp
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
                    VStack {
                        LoaderView()
                        Text("Loading Pokémon List...")
                            .font(.footnote)
                    }
                    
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
                                        .task {
                                            if value == store.pokemons.last {
                                                await store.send(.loadMoreItems).finish()
                                            }
                                        }
                                }
                            }
                        }
                        .padding(EdgeInsets(top: 10, leading: 20, bottom: 20, trailing: 20))
                        if store.isLoading {
                            VStack {
                                LoaderView()
                            }
                        }
                    }
                    .refreshable {
                        await store.send(.refreshTapped).finish()
                    }
                }
            }
            .navigationTitle("Pokédex")
            .task {
                await store.send(.initialLoad).finish()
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

#Preview("Loading") {
    ListView(
        store: Store(
            initialState: PokemonListFeature.State(isLoading: true)
        ) {
            PokemonListFeature()
        } withDependencies: {
            $0.listClient.fetchList = { _ in
                try await Task.sleep(for: .seconds(60))
                return ([], nil)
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
