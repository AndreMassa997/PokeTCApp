//
//  Model.swift
//  TCAApp
//
//  Created by Andrea Massari on 06/12/2026.
//

import ComposableArchitecture
import Foundation

struct PokemonSummary: Equatable, Identifiable, Decodable, Sendable {
    let name: String
    let url: URL
    var id: Int
    
    var displayName: String {
        name.capitalized
    }
}

private struct PokemonListResponse: Decodable {
    let results: [PokemonSummary]
}

struct PokemonClient: Sendable {
    var fetchList: @Sendable (_ limit: Int) async throws -> [PokemonSummary]
}

extension PokemonClient: DependencyKey {
    static let liveValue = Self(
        fetchList: { limit in
            var components = URLComponents(string: "https://pokeapi.co/api/v2/pokemon")!
            components.queryItems = [.init(name: "limit", value: "\(limit)")]
            
            let (data, response) = try await URLSession.shared.data(from: components.url!)
            guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(PokemonListResponse.self, from: data)
            return decoded.results
        }
    )
    
    static let testValue = Self(fetchList: { _ in [] })
}

extension DependencyValues {
    var pokemonClient: PokemonClient {
        get { self[PokemonClient.self] }
        set { self[PokemonClient.self] = newValue }
    }
}
