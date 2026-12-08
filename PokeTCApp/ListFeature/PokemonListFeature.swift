//
//  PokemonListFeature.swift
//  TCAApp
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
        var pageSize = 20
    }
    
    enum Action: Equatable {
        case task
        case refreshTapped
        case pokemonsLoaded([PokemonModel])
        case pokemonsFailed(String)
    }
    
    enum CancelID { case fetchPokemons }
    
    @Dependency(\.listClient) var listClient
    
    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                guard state.pokemons.isEmpty else { return .none }
                return startLoading(state: &state)
            case .refreshTapped:
                return startLoading(state: &state)
            case let .pokemonsLoaded(items):
                state.isLoading = false
                state.errorMessage = nil
                state.pokemons = items
                return .none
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
        let limit = state.pageSize
        
        return .run { send in
            do {
                let items = try await listClient.fetchList(limit)
                await send(.pokemonsLoaded(items))
            } catch is CancellationError {
                // Ignore cancellation when leaving the screen or starting a fresh fetch
            } catch {
                await send(.pokemonsFailed("Unable to load Pokémon list due to \(error)"))
            }
        }
        .cancellable(id: CancelID.fetchPokemons, cancelInFlight: true)
    }
}
