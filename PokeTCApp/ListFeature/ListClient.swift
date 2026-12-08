//
//  ListModel.swift
//  PokeTCApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import ComposableArchitecture
import Foundation

struct ListClient: Sendable {
    var fetchList: @Sendable (_ limit: Int) async throws -> [PokemonModel]
}

extension ListClient: DependencyKey {
    static let liveValue = Self(
        fetchList: { limit in
            var components = URLComponents(string: "https://pokeapi.co/api/v2/pokemon")!
            components.queryItems = [.init(name: "limit", value: "\(limit)")]
            
            let (data, response) = try await URLSession.shared.data(from: components.url!)
            guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
                print("🔴 API Error: \(response.description)")
                throw URLError(.badServerResponse)
            }
            guard let results = try JSONDecoder().decode(ListModel.self, from: data).results else {
                print("🔴 API Error: decoding error")
                throw URLError(.cannotDecodeContentData)
            }
            let pokemons = try await withThrowingTaskGroup(of: (id: Int, pokemon: PokemonModel).self) { group in
                for (id, item) in results.enumerated() {
                    group.addTask {
                        try await fetchPokemon(from: item.url)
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
            return pokemons
        }
    )
    
    private static func fetchPokemon(from url: URL?) async throws -> (id: Int, pokemon: PokemonModel) {
        guard let url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
            print("🔴 API Error: \(response.description)")
            throw URLError(.badServerResponse)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let pokemon = try decoder.decode(PokemonModel.self, from: data)
        return (pokemon.id, pokemon)
    }
    
    static let testValue = Self(fetchList: { _ in [] })
}

extension DependencyValues {
    var listClient: ListClient {
        get { self[ListClient.self] }
        set { self[ListClient.self] = newValue }
    }
}
