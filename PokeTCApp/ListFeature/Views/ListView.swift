//
//  ListView.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import SwiftUI
import ComposableArchitecture

struct ListView: View {
    @Bindable var store: StoreOf<PokemonListFeature>
    
    private var columns: [GridItem] {
        Array(repeating: .init(.adaptive(minimum: 120)), count: 2)
    }
    
    private var displayedPokemons: [PokemonModel] {
        if store.isSearching {
            return store.search.results ?? []
        }
        return store.pokemons
    }

    private var isActiveLoading: Bool {
        store.isSearching ? store.search.isLoading : store.isLoading
    }
    
    struct DisplayError: Equatable {
        let message: String
        let imageName: String
        let buttonTitle: String
    }

    private var activeDisplayError: DisplayError? {
        if store.isSearching {
            guard let searchError = store.search.error else { return nil }
            switch searchError {
            case .notFound:
                return DisplayError(
                    message: "The searched pokémon is not found",
                    imageName: "exclamationmark.magnifyingglass",
                    buttonTitle: "Reset search"
                )
            case .offline:
                return DisplayError(
                    message: "You are offline. Check your connection.",
                    imageName: "wifi.slash",
                    buttonTitle: "Try again"
                )
            case let .server(code):
                let suffix = code.map { " (HTTP \($0))" } ?? ""
                return DisplayError(
                    message: "Unable to load pokémons\(suffix).",
                    imageName: "wifi.exclamationmark",
                    buttonTitle: "Try again"
                )
            }
        } else {
            guard let listError = store.error else { return nil }
            switch listError {
            case .serverError(let error):
                return DisplayError(
                    message: "Unable to load pokémons: \(error.localizedDescription)",
                    imageName: "wifi.exclamationmark",
                    buttonTitle: "Try again"
                )
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                Image("logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 100)
                PokemonSearchView(store: store.scope(state: \.search, action: \.search))
                
                gridContent
            }
            .padding(.horizontal, 16)
            .refreshable {
                await store.send(.refreshTapped).finish()
            }
            .task {
                await store.send(.initialLoad).finish()
            }
        }
    }
    
    @ViewBuilder
    private var gridContent: some View {
        if isActiveLoading && displayedPokemons.isEmpty {
            VStack(spacing: 8) {
                LoaderView()
                Text(store.isSearching ? "Searching Pokémon..." : "Loading Pokémon List...")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 32)
        } else if let error = activeDisplayError, displayedPokemons.isEmpty {
            ContentUnavailableView {
                Label("", systemImage: error.imageName)
            } description: {
                Text(error.message)
            } actions: {
                Button(error.buttonTitle) {
                    if store.isSearching {
                        store.send(.search(.clear))
                    } else {
                        store.send(.refreshTapped)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        } else {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(displayedPokemons) { pokemon in
                    NavigationLink {
                        // Destination dettaglio
                    } label: {
                        PokemonCell(pokemon: pokemon)
                            .task(id: pokemon.id) {
                                guard !store.isSearching, pokemon.id == displayedPokemons.last?.id else {
                                    return
                                }
                                await store.send(.loadMoreItems).finish()
                            }
                    }
                }
            }
            .padding(.vertical, 10)

            if !store.isSearching && store.isLoading {
                LoaderView()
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
            initialState: .init(
                isLoading: true
            )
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

#Preview("Server Error State") {
    ListView(
        store: Store(
            initialState: .init(
                error: .serverError(NSError(domain: "", code: 0))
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

#Preview("Pokemon not found error state") {
    ListView(
        store: Store(
            initialState: PokemonListFeature.State(
                search: .init(
                    query: "Test",
                    error: .notFound
                ),
                error: .none,
            )
        ) {
            PokemonListFeature()
        } withDependencies: {
            $0.listClient.fetchPokemon = { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
    )
}
