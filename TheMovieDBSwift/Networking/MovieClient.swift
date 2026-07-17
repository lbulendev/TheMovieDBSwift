//
//  MovieClient.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// Thin, typed wrapper over the TMDB API, authenticated with a v4 read access token.
struct MovieClient: Sendable {
    private let network: any NetworkService
    private let bearerToken: String

    init(network: any NetworkService, bearerToken: String) {
        self.network = network
        self.bearerToken = bearerToken
    }

    func discoverMovies() async throws -> [Movie] {
        let endpoint = Endpoint(
            path: "discover/movie",
            queryItems: [
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
            ],
            headers: tmdbHeaders()
        )
        let response: MovieResponse = try await network.fetch(endpoint)
        return response.results
    }

    /// GET /search/movie?query=… — full-text title search.
    func searchMovies(query: String) async throws -> [Movie] {
        let endpoint = Endpoint(
            path: "search/movie",
            queryItems: [
                URLQueryItem(name: "query", value: query),
            ],
            headers: tmdbHeaders()
        )
        let response: MovieResponse = try await network.fetch(endpoint)
        return response.results
    }

    /// GET /search/multi?query=… — movies and TV series in one ranked list.
    /// Person results are skipped during decoding.
    func searchAll(query: String) async throws -> [MediaItem] {
        let endpoint = Endpoint(
            path: "search/multi",
            queryItems: [
                URLQueryItem(name: "query", value: query),
            ],
            headers: tmdbHeaders()
        )
        let response: MultiSearchResponse = try await network.fetch(endpoint)
        return response.results
    }

    /// GET /tv/{id}?append_to_response=credits — series details plus cast
    /// and crew in one request.
    func tvShowDetails(id: Int) async throws -> TVShowDetails {
        let endpoint = Endpoint(
            path: "tv/\(id)",
            queryItems: [
                URLQueryItem(name: "append_to_response", value: "credits"),
            ],
            headers: tmdbHeaders()
        )
        return try await network.fetch(endpoint)
    }

    /// GET /movie/{id}?append_to_response=credits — details plus cast and
    /// crew in one request instead of a second /credits round trip.
    func movieDetails(id: Int) async throws -> MovieDetails {
        let endpoint = Endpoint(
            path: "movie/\(id)",
            queryItems: [
                URLQueryItem(name: "append_to_response", value: "credits"),
            ],
            headers: tmdbHeaders()
        )
        return try await network.fetch(endpoint)
    }

    private func tmdbHeaders() -> [String: String] {
        Endpoint.bearerHeader(token: bearerToken)
            .merging(Endpoint.acceptJSONHeader()) { current, _ in current }
    }
}

extension MovieClient {
    static let tmdbBaseURL = URL(string: "https://api.themoviedb.org/3")!

    /// The production client. The token lands in Info.plist via Secrets.xcconfig.
    static func live() -> MovieClient {
        guard let token = Bundle.main.object(forInfoDictionaryKey: "TMDBToken") as? String,
              !token.isEmpty else {
            fatalError("TMDBToken missing — set TMDBToken in Secrets.xcconfig (see Secrets.xcconfig.template)")
        }
        return MovieClient(
            network: URLSessionNetworkService(baseURL: tmdbBaseURL),
            bearerToken: token
        )
    }
}

#if DEBUG
extension MovieClient {
    /// A client for unit tests and previews: `respond` supplies the raw response
    /// for each request (or throws), so nothing touches the network and no real
    /// token is needed.
    static func test(
        bearerToken: String = "unit-test-token",
        respond: @escaping @Sendable (Endpoint) throws -> Data
    ) -> MovieClient {
        MovieClient(
            network: MockNetworkService(respond: respond),
            bearerToken: bearerToken
        )
    }
}
#endif
