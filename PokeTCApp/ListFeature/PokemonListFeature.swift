//
//  PokemonListFeature.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import ComposableArchitecture
import Foundation

@Reducer
struct PokemonListFeature {
    @ObservableState
    struct State: Equatable {
        var pokemons: [PokemonModel] = []
        var searchedPokemons: [PokemonModel]?
        var isLoading = false
        var errorMessage: String?
        var nextURL: URL?
        var searchText: String = ""
        
        var isSearching: Bool {
            !searchText.isEmpty
        }
    }
    
    enum Action: BindableAction, Equatable {
        case binding(BindingAction<State>)
        case initialLoad
        case refreshTapped
        case pokemonsLoaded([PokemonModel], nextURL: URL?)
        case pokemonsFound([PokemonModel])
        case loadMoreItems
        case pokemonsFailed(String)
        case resetResearch
    }
    
    enum CancelID { case fetchPokemons, searchPokemons }
    
    @Dependency(\.listClient) var listClient
    
    var body: some ReducerOf<Self> {
        BindingReducer()
        
        Reduce { state, action in
            switch action {
            case .binding(\.searchText):
                return searchPokemon(idOrName: state.searchText, state: &state)
            case .binding:
                    return .none
            case .initialLoad:
                guard state.pokemons.isEmpty else { return .none }
                return startLoading(state: &state)
            case .refreshTapped:
                state.pokemons.removeAll()
                state.nextURL = nil
                return startLoading(state: &state)
            case let .pokemonsLoaded(items, url):
                state.isLoading = false
                state.errorMessage = nil
                state.pokemons += items
                state.nextURL = url
                return .none
            case .pokemonsFound(let items):
                state.isLoading = false
                state.errorMessage = nil
                state.searchedPokemons = items
                return.none
            case .loadMoreItems:
                state.isLoading = true
                state.errorMessage = nil
                return startLoading(state: &state)
            case let .pokemonsFailed(message):
                state.isLoading = false
                state.errorMessage = message
                if state.isSearching {
                    state.searchedPokemons = nil
                }
                return .none
            case .resetResearch:
                state.searchedPokemons = nil
                state.searchText = ""
                return .none
            }
        }
    }
    
    private func startLoading(state: inout State) -> Effect<Action> {
        state.isLoading = true
        state.errorMessage = nil
        let url = state.nextURL ?? URL(string: "https://pokeapi.co/api/v2/pokemon?offset=0&limit=20")!
        
        return .run { send in
            do {
                let items = try await listClient.fetchList(url)
                try await Task.sleep(for: .seconds(2))
                await send(.pokemonsLoaded(items.pokemons, nextURL: items.nextURL))
            } catch is CancellationError {
                // Ignore cancellation when leaving the screen or starting a fresh fetch
            } catch {
                await send(.pokemonsFailed("Unable to load Pokémon list due to \(error)"))
            }
        }
        .cancellable(id: CancelID.fetchPokemons, cancelInFlight: true)
    }
    
    private func searchPokemon(idOrName: String, state: inout State) -> Effect<Action> {
        state.isLoading = true
        state.errorMessage = nil
        
        guard !idOrName.isEmpty else { return .none }
        
        var pokemonsFound: [PokemonModel] = []
        if let searchedID = Int(idOrName), let pokemonFound = state.pokemons.first(where: { $0.id == searchedID }) {
            pokemonsFound = [pokemonFound]
        } else {
            pokemonsFound = state.pokemons.filter({ $0.name.lowercased().contains(idOrName.lowercased()) })
        }
        
        guard pokemonsFound.isEmpty else {
            return .send(.pokemonsFound(pokemonsFound))
        }
        
        let url = URL(string: "https://pokeapi.co/api/v2/pokemon/\(idOrName.lowercased())")!
        return .run { send in
            guard let pokemon = try? await listClient.fetchPokemon(url).pokemon else {
                await send(.pokemonsFailed("Pokemon not found"))
                return
            }
            await send(.pokemonsFound([pokemon]))
        }
        .cancellable(id: CancelID.searchPokemons, cancelInFlight: true)
    }
}
