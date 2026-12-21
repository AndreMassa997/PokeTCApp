//
//  PokemonSearchFeature.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 21/12/2026.
//

import Foundation
import ComposableArchitecture

@Reducer
struct PokemonSearchFeature {
    
    @ObservableState
    struct State: Equatable {
        @Shared(.inMemory("cachedPokemons")) var cachedPokemons: [PokemonModel] = []
        var query: String = ""
        var results: [PokemonModel]?
        var isLoading = false
        var error: SearchError?
    }
    
    enum SearchError: Error, Equatable, Sendable {
        case notFound
        case offline
        case server(code: Int?)
    }
    
    enum Action: BindableAction, Equatable {
        case binding(BindingAction<State>)
        case debouncedSearch
        case localMatch([PokemonModel])
        case remoteResponse(Result<PokemonModel, SearchError>)
        case clear
        case delegate(Delegate)
        
        enum Delegate: Equatable {
            case didSelectPokemon(PokemonModel)
            case didClearSearch
        }
    }
    
    private enum CancelID { case search }
    
    @Dependency(\.listClient) var listClient
    
    var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding(\.query):
                let trimmed = state.query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    state.results = nil
                    state.error = nil
                    state.isLoading = false
                    return .merge(
                        .cancel(id: CancelID.search),
                        .send(.delegate(.didClearSearch))
                    )
                }
                
                // Local search
                let localMatches: [PokemonModel]
                if let id = Int(trimmed), let match = state.cachedPokemons.first(where: { $0.id == id }) {
                    localMatches = [match]
                } else {
                    localMatches = state.cachedPokemons.filter {
                        $0.name.localizedCaseInsensitiveContains(trimmed)
                    }
                }
                if !localMatches.isEmpty {
                    state.error = nil
                    state.results = localMatches
                    return .cancel(id: CancelID.search)
                }
                
                // Remote search
                state.isLoading = true
                state.error = nil
                
                return .run { [listClient] send in
                    let url = URL(string: "https://pokeapi.co/api/v2/pokemon/\(trimmed.lowercased())")!
                    do {
                        let pokemon = try await listClient.fetchPokemon(url).pokemon
                        await send(.remoteResponse(.success(pokemon)))
                    } catch is CancellationError {
                        // Ignora cancellazione
                    } catch {
                        let searchError: SearchError
                        if let urlError = error as? URLError {
                            switch urlError.code {
                            case .notConnectedToInternet, .networkConnectionLost:
                                searchError = .offline
                            case .fileDoesNotExist:
                                searchError = .notFound
                            default:
                                searchError = .server(code: urlError.errorCode)
                            }
                        } else {
                            searchError = .notFound
                        }
                        await send(.remoteResponse(.failure(searchError)))
                    }
                }
                .cancellable(id: CancelID.search, cancelInFlight: true)
                
            case .clear:
                state.query = ""
                state.results = nil
                state.error = nil
                state.isLoading = false
                return .merge(
                    .cancel(id: CancelID.search),
                    .send(.delegate(.didClearSearch))
                )
            case let .remoteResponse(.success(pokemon)):
                state.isLoading = false
                state.error = nil
                state.results = [pokemon]
                return .none
            case let .remoteResponse(.failure(error)):
                state.isLoading = false
                state.results = nil
                state.error = error
                return .none
            case .binding, .debouncedSearch, .localMatch, .delegate:
                return .none
            }
        }
    }
}
