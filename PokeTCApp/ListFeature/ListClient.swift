//
//  ListModel.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import ComposableArchitecture
import Foundation

struct ListClient: Sendable {
    var fetchList: @Sendable (_ url: URL) async throws -> (pokemons: [PokemonModel], nextURL: URL?)
    var fetchPokemon: @Sendable (_ url: URL) async throws -> (id: Int, pokemon: PokemonModel)
}

extension ListClient: DependencyKey {
    static let liveValue = live()
    
    static func live(session: URLSession = .shared) -> Self {
        Self(
            fetchList: { url in
                try await fetchList(from: url, session: session)
            },
            fetchPokemon: { url in
                try await fetchPokemon(from: url, session: session)
            }
        )
    }
    
    private static func fetchList(from url: URL, session: URLSession) async throws -> (pokemons: [PokemonModel], nextURL: URL?) {
        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
            print("🔴 API Error: \(response.description)")
            throw URLError(.badServerResponse)
        }
        guard let list = try? JSONDecoder().decode(ListModel.self, from: data),
              let results = list.results else {
            print("🔴 API Error: decoding error")
            throw URLError(.cannotDecodeContentData)
        }
        let pokemons = try await withThrowingTaskGroup(of: (id: Int, pokemon: PokemonModel).self) { group in
            for item in results {
                group.addTask {
                    try await fetchPokemon(from: item.url, session: session)
                }
            }
            var pokemons: [(id: Int, pokemon: PokemonModel)] = []
            pokemons.reserveCapacity(results.count)
            for try await pair in group {
                pokemons.append(pair)
            }
            return pokemons
                .sorted { $0.id < $1.id }
                .map(\.pokemon)
        }
        return (pokemons, list.next)
    }
    
    private static func fetchPokemon(from url: URL?, session: URLSession) async throws -> (id: Int, pokemon: PokemonModel) {
        guard let url else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse else {
            print("🔴 API Error: \(response.description)")
            throw URLError(.badServerResponse)
        }
        guard 404 != httpResponse.statusCode else {
            throw URLError(.fileDoesNotExist)
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let pokemon = try decoder.decode(PokemonModel.self, from: data)
        return (pokemon.id, pokemon)
    }
}

extension DependencyValues {
    var listClient: ListClient {
        get { self[ListClient.self] }
        set { self[ListClient.self] = newValue }
    }
}
