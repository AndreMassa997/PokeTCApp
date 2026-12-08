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
        var isLoading = false
        var errorMessage: String?
        var nextURL: URL?
    }
    
    enum Action: Equatable {
        case initialLoad
        case refreshTapped
        case pokemonsLoaded([PokemonModel], nextURL: URL?)
        case loadMoreItems
        case pokemonsFailed(String)
    }
    
    enum CancelID { case fetchPokemons }
    
    @Dependency(\.listClient) var listClient
    
    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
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
            case .loadMoreItems:
                state.isLoading = true
                state.errorMessage = nil
                return startLoading(state: &state)
            case let .pokemonsFailed(message):
                state.isLoading = false
                state.errorMessage = message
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
                await send(.pokemonsLoaded(items.pokemons, nextURL: items.nextURL))
            } catch is CancellationError {
                // Ignore cancellation when leaving the screen or starting a fresh fetch
            } catch {
                await send(.pokemonsFailed("Unable to load Pokémon list due to \(error)"))
            }
        }
        .cancellable(id: CancelID.fetchPokemons, cancelInFlight: true)
    }
}
