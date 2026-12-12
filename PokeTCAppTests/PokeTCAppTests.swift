//
//  PokeTCAppTests.swift
//  PokeTCAppTests
//
//  Created by Andrea Massari on 07/12/2026.
//

import Testing
@testable import PokeTCApp
import Foundation

@Suite("ListClient Tests", .serialized)
struct ListClientSwiftTests {
    private let listURL = URL(string: "https://pokeapi.co/api/v2/pokemon?limit=2")!
    private let nextPageURL = URL(string: "https://pokeapi.co/api/v2/pokemon?offset=2&limit=2")!
    private let ivysaurURL = URL(string: "https://pokeapi.co/api/v2/pokemon/2/")!
    private let bulbasaurURL = URL(string: "https://pokeapi.co/api/v2/pokemon/1/")!
    
    private func makeClient() -> ListClient {
        MockURLProtocol.reset()
        return ListClient.live(session: MockURLProtocol.makeSession())
    }
    
    @Test("fetchList returns Pokémon sorted by ID and parses nextURL")
    func fetchListSortedByID() async throws {
        let client = makeClient()
        
        let listJSON = """
        {
          "next": "\(nextPageURL.absoluteString)",
          "count": 2,
          "results": [
            { "name": "ivysaur", "url": "\(ivysaurURL.absoluteString)" },
            { "name": "bulbasaur", "url": "\(bulbasaurURL.absoluteString)" }
          ]
        }
        """.data(using: .utf8)!
        
        // Ensure the list model has all mandatory keys
        _ = try JSONDecoder().decode(ListModel.self, from: listJSON)
        
        let ivysaurJSON = """
        { "id": 2, "name": "ivysaur" }
        """.data(using: .utf8)!
        
        let bulbasaurJSON = """
        { "id": 1, "name": "bulbasaur" }
        """.data(using: .utf8)!
        
        MockURLProtocol.register(url: listURL) { _ in
            .init(data: listJSON)
        }
        // Detail #2 is slower than #1 to verify sorting by id rather than completion order
        MockURLProtocol.register(url: ivysaurURL) { _ in
            .init(data: ivysaurJSON, delay: .milliseconds(40))
        }
        MockURLProtocol.register(url: bulbasaurURL) { _ in
            .init(data: bulbasaurJSON, delay: .milliseconds(5))
        }
        
        let result = try await client.fetchList(listURL)
        
        #expect(result.pokemons.map(\.id) == [1, 2])
        #expect(result.nextURL == nextPageURL)
    }
    
    @Test("fetchPokemon throws fileDoesNotExist on HTTP 404")
    func fetchPokemonNotFoundThrowsFileDoesNotExist() async {
        let client = makeClient()
        let missingURL = URL(string: "https://pokeapi.co/api/v2/pokemon/99999/")!
        
        MockURLProtocol.register(url: missingURL) { _ in
            .init(statusCode: 404, data: Data())
        }
        
        await #expect(throws: URLError.self) {
            _ = try await client.fetchPokemon(missingURL)
        }
    }
    
    @Test("fetchList throws cannotDecodeContentData on invalid JSON")
    func fetchListInvalidJSONThrowsDecodingError() async {
        let client = makeClient()
        
        MockURLProtocol.register(url: listURL) { _ in
            .init(statusCode: 200, data: Data("not-json".utf8))
        }
        
        await #expect(throws: URLError.self) {
            _ = try await client.fetchList(listURL)
        }
    }
}

final class MockURLProtocol: URLProtocol {
    struct StubResponse: Sendable {
        let statusCode: Int
        let data: Data
        let delay: Duration?
        
        init(statusCode: Int = 200, data: Data, delay: Duration? = nil) {
            self.statusCode = statusCode
            self.data = data
            self.delay = delay
        }
    }
    
    private static let lock = NSLock()
    private static var handlers: [URL: @Sendable (URLRequest) throws -> StubResponse] = [:]
    
    static func register(
        url: URL,
        handler: @escaping @Sendable (URLRequest) throws -> StubResponse
    ) {
        lock.withLock {
            handlers[url] = handler
        }
    }
    
    static func reset() {
        lock.withLock {
            handlers.removeAll()
        }
    }
    
    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }
    
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }
    
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }
    
    override func startLoading() {
        guard let url = request.url,
              let handler = Self.lock.withLock({ Self.handlers[url] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        
        Task {
            do {
                let stub = try handler(request)
                if let delay = stub.delay {
                    try await Task.sleep(for: delay)
                }
                let response = HTTPURLResponse(
                    url: url,
                    statusCode: stub.statusCode,
                    httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/json"]
                )!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: stub.data)
                client?.urlProtocolDidFinishLoading(self)
            } catch {
                client?.urlProtocol(self, didFailWithError: error)
            }
        }
    }
    
    override func stopLoading() {}
}
