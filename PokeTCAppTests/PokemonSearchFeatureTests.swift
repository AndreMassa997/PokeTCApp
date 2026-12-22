//
//  PokemonSearchFeatureTests.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 22/12/2026.
//

import Testing
@testable import PokeTCApp
import Foundation
import ComposableArchitecture

@Suite("Search Feature Tests", .serialized)
struct SearchFeatureTests {
    private var pokemon1: PokemonModel {
        JsonsTestClass.pokemonModel(for: "bulbasaur")
    }
    
    private var pokemon2: PokemonModel {
        JsonsTestClass.pokemonModel(for: "ivysaur")
    }
    
    private var pokemon3: PokemonModel {
        JsonsTestClass.pokemonModel(for: "venusaur")
    }
    
    @Test("Local match returns cached Pokémon without remote call")
    func localMatchSkipsNetwork() async {
        let store = await TestStore(
            initialState: PokemonSearchFeature.State(cachedPokemons: [pokemon1, pokemon2])
        ) {
            PokemonSearchFeature()
        } withDependencies: {
            $0.listClient.fetchPokemon = { _ in
                Issue.record("fetchPokemon should not be called on local match")
                fatalError("Unexpected network call")
            }
        }
        
        await store.send(\.binding.query, "bulb") {
            $0.query = "bulb"
            $0.error = nil
            $0.results = [pokemon1]
        }
    }
    
//    @Test("Debounce cancels previous in-flight search and fetches only latest query")
//    func debounceCancelsPreviousQuery() async {
//        let clock = TestClock()
//        let recorder = URLRecorder()
//        
//        let store = await TestStore(
//            initialState: PokemonSearchFeature.State()
//        ) {
//            PokemonSearchFeature()
//        } withDependencies: {
//            $0.continuousClock = clock
//            $0.listClient.fetchPokemon = { url in
//                await recorder.append(url)
//                return (id: 1, pokemon: pokemon1)
//            }
//        }
//        
//        await store.send(\.binding.query, "b") {
//            $0.query = "b"
//            $0.isLoading = true
//            $0.error = nil
//        }
//        
//        await clock.advance(by: .milliseconds(150))
//        
//        await store.send(\.binding.query, "bul") {
//            $0.query = "bul"
//            $0.isLoading = true
//            $0.error = nil
//        }
//        
//        await clock.advance(by: .milliseconds(200))
//        let checkForEmptiness = await recorder.urls.isEmpty
//        #expect(checkForEmptiness)
//        
//        // Completa il debounce
//        await clock.advance(by: .milliseconds(150))
//        
//        await store.receive(\.remoteResponse.success, pokemon1) {
//            $0.isLoading = false
//            $0.error = nil
//            $0.results = [pokemon1]
//        }
//        
//        let urls = await recorder.urls
//        #expect(urls.count == 1)
//        #expect(urls.first?.lastPathComponent == "bul")
//    }
    
    @Test("Offline error maps to SearchError.offline")
    func offlineErrorMapping() async {
        let clock = TestClock()
        
        let store = await TestStore(
            initialState: PokemonSearchFeature.State()
        ) {
            PokemonSearchFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.listClient.fetchPokemon = { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
        
        await store.send(\.binding.query, "mew") {
            $0.query = "mew"
            $0.isLoading = true
            $0.error = nil
        }
        
        await clock.advance(by: .milliseconds(350))
        
        await store.receive(\.remoteResponse.failure, .offline) {
            $0.isLoading = false
            $0.results = nil
            $0.error = .offline
        }
    }
    
    @Test("Clear resets state and emits delegate didClearSearch")
    func clearResetsStateAndEmitsDelegate() async {
        let store = await TestStore(
            initialState: PokemonSearchFeature.State(
                query: "bulbasaur",
                results: [pokemon1],
                isLoading: false,
                error: nil
            )
        ) {
            PokemonSearchFeature()
        }
        
        await store.send(.clear) {
            $0.query = ""
            $0.results = nil
            $0.error = nil
            $0.isLoading = false
        }
        
        await store.receive(\.delegate)
    }
}

private actor URLRecorder {
    private(set) var urls: [URL] = []
    func append(_ url: URL) { urls.append(url) }
}

private final class JsonsTestClass {
    static func pokemonModel(for name: String) -> PokemonModel {
        let bundle = Bundle(for: JsonsTestClass.self).url(
            forResource: name,
            withExtension: "json",
        )!
        
        let data = try! Data(contentsOf: bundle)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try! decoder.decode(PokemonModel.self, from: data)
    }
}
