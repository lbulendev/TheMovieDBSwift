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
            headers: Endpoint.bearerHeader(token: bearerToken)
                .merging(Endpoint.acceptJSONHeader()) { current, _ in current }
        )
        let response: MovieResponse = try await network.fetch(endpoint)
        return response.results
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
