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
    enum LoadingError: Error, Equatable, Sendable {
        case serverError(Error)
        
        static func == (lhs: PokemonListFeature.LoadingError, rhs: PokemonListFeature.LoadingError) -> Bool {
            switch (lhs, rhs) {
            case (.serverError(let lhsError), .serverError(let rhsError)):
                return lhsError.localizedDescription == rhsError.localizedDescription
            }
        }
    }
    
    @ObservableState
    struct State: Equatable {
        var pokemons: [PokemonModel] = []
        var search = PokemonSearchFeature.State()
        var isLoading = false
        var error: LoadingError?
        var nextURL: URL?
        
        var isSearching: Bool {
            !search.query.isEmpty
        }
    }
    
    enum Action: Equatable {
        case search(PokemonSearchFeature.Action)
        case initialLoad
        case refreshTapped
        case pokemonsLoaded([PokemonModel], nextURL: URL?)
        case loadMoreItems
        case pokemonsFailed(LoadingError)
    }
    
    enum CancelID { case fetchPokemons }
    
    @Dependency(\.listClient) var listClient
    
    var body: some ReducerOf<Self> {
        Scope(state: \.search, action: \.search) {
            PokemonSearchFeature()
        }
        
        Reduce { state, action in
            switch action {
            case .initialLoad:
                guard state.pokemons.isEmpty else { return .none }
                return startLoading(state: &state)
            case .refreshTapped:
                state.pokemons.removeAll()
                state.search.$cachedPokemons.withLock { $0 = state.pokemons }
                state.nextURL = nil
                return startLoading(state: &state)
            case .pokemonsLoaded(let items, let url):
                state.isLoading = false
                state.error = nil
                state.pokemons += items
                state.search.$cachedPokemons.withLock { $0 = state.pokemons }
                state.nextURL = url
                return .none
            case .loadMoreItems:
                state.isLoading = true
                state.error = nil
                return startLoading(state: &state)
            case .pokemonsFailed(let error):
                state.isLoading = false
                state.error = error
                return .none
            case .search(.delegate(.didClearSearch)):
                state.error = nil
                return .none
            case .search:
                return .none
            }
        }
    }
    
    private func startLoading(state: inout State) -> Effect<Action> {
        state.isLoading = true
        state.error = nil
        let url = state.nextURL ?? URL(string: "https://pokeapi.co/api/v2/pokemon?offset=0&limit=20")!
        
        return .run { send in
            do {
                let items = try await listClient.fetchList(url)
                try await Task.sleep(for: .seconds(2))
                await send(.pokemonsLoaded(items.pokemons, nextURL: items.nextURL))
            } catch is CancellationError {
                // Ignore cancellation when leaving the screen or starting a fresh fetch
            } catch {
                await send(.pokemonsFailed(.serverError(error)))
            }
        }
        .cancellable(id: CancelID.fetchPokemons, cancelInFlight: true)
    }
}
