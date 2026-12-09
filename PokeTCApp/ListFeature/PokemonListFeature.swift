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
        case pokemonNotFound
        
        static func == (lhs: PokemonListFeature.LoadingError, rhs: PokemonListFeature.LoadingError) -> Bool {
            switch (lhs, rhs) {
            case (.serverError(let lhsError), .serverError(let rhsError)):
                return lhsError.localizedDescription == rhsError.localizedDescription
            case (.pokemonNotFound, .pokemonNotFound):
                return true
            default:
                return false
            }
        }
        
        var message: String {
            switch self {
            case .serverError(let error):
                "Unable to load pokémons due to the following error: \(error.localizedDescription)"
            case .pokemonNotFound:
                "The searched pokémon is not found"
            }
        }
        
        var imageName: String {
            switch self {
            case .serverError:
                "wifi.exclamationmark"
            case .pokemonNotFound:
                "exclamationmark.magnifyingglass"
            }
        }
        
        var buttonText: String {
            switch self {
            case .serverError:
                "Try again"
            case .pokemonNotFound:
                "Reset search"
            }
        }
    }
    
    @ObservableState
    struct State: Equatable {
        var pokemons: [PokemonModel] = []
        var searchedPokemons: [PokemonModel]?
        var isLoading = false
        var error: LoadingError?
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
        case pokemonsFailed(LoadingError)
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
            case .pokemonsLoaded(let items, let url):
                state.isLoading = false
                state.error = nil
                state.pokemons += items
                state.nextURL = url
                return .none
            case .pokemonsFound(let items):
                state.isLoading = false
                state.error = nil
                state.searchedPokemons = items
                return.none
            case .loadMoreItems:
                state.isLoading = true
                state.error = nil
                return startLoading(state: &state)
            case .pokemonsFailed(let error):
                state.isLoading = false
                state.error = error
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
    
    private func searchPokemon(idOrName: String, state: inout State) -> Effect<Action> {
        state.isLoading = true
        state.error = nil
        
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
            do {
                let pokemon = try await listClient.fetchPokemon(url).pokemon
                await send(.pokemonsFound([pokemon]))
            } catch {
                guard case URLError.fileDoesNotExist = error else {
                    await send(.pokemonsFailed(.serverError(error)))
                    return
                }
                await send(.pokemonsFailed(.pokemonNotFound))
            }
            guard let pokemon = try? await listClient.fetchPokemon(url).pokemon else {
                await send(.pokemonsFailed(.pokemonNotFound))
                return
            }
            await send(.pokemonsFound([pokemon]))
        }
        .cancellable(id: CancelID.searchPokemons, cancelInFlight: true)
    }
}
