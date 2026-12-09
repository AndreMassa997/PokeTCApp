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
    
    private var items: [GridItem] {
        Array(repeating: .init(.adaptive(minimum: 120)), count: 2)
    }
    
    private var pokemons: [PokemonModel] {
        guard store.isSearching else {
            return store.pokemons
        }
        return store.searchedPokemons ?? []
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                Image("logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 100)
                TextField("Search name or id", text: $store.searchText)
                    .padding(.horizontal, 40)
                    .frame(height: 45)
                    .background(Color(#colorLiteral(red: 0.9294475317, green: 0.9239223003, blue: 0.9336946607, alpha: 1)))
                    .clipped()
                    .cornerRadius(22)
                    .overlay(
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.gray)
                                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 16)
                            if store.isSearching {
                                Button {
                                    store.send(.resetResearch)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.gray)
                                        .frame(width: 30,
                                               height: 30, alignment: .trailing)
                                        .padding(.trailing, 16)
                                }
                            }
                        }
                    )
                if store.isLoading && pokemons.isEmpty {
                    VStack {
                        LoaderView()
                        Text("Loading Pokémon List...")
                            .font(.footnote)
                    }
                } else if let errorMessage = store.errorMessage, pokemons.isEmpty {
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
                    LazyVGrid(columns: items, spacing: 20) {
                        ForEach(pokemons){ value in
                            NavigationLink{
                                
                            } label: {
                                PokemonCell(pokemon: value)
                                    .task {
                                        if value == pokemons.last {
                                            await store.send(.loadMoreItems).finish()
                                        }
                                    }
                            }
                        }
                    }
                    .padding(.vertical, 10)
                    
                    if store.isLoading {
                        VStack {
                            LoaderView()
                        }
                    }
                }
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
}

private struct PokemonList: View {
    let pokemons: [PokemonModel]
    var onScrollBottom: () async -> Void
    
   
    
    var body: some View {
        
    }
}

private struct PokemonSearchResultList: View {
    let pokemons: [PokemonModel]
    
    var items: [GridItem] {
        Array(repeating: .init(.adaptive(minimum: 120)), count: 2)
    }
    
    var body: some View {
        VStack {
            LazyVGrid(columns: items, spacing: 20) {
                ForEach(pokemons){ value in
                    NavigationLink{
                        
                    } label: {
                        PokemonCell(pokemon: value)
                    }
                }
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
