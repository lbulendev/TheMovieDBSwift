//
//  SmokeTests.swift
//  TheMovieDBSwiftTests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation
import Testing
@testable import TheMovieDBSwift

// Critical path only: decode a response, build a request, fetch through the
// stack, land movies in the view model. If anything here fails, stop and fix
// before reading other results.
@Suite("Smoke", .tags(.smoke))
struct SmokeTests {

    @Suite("Decoding", .tags(.decoding))
    struct Decoding {
        @Test("A typical movie decodes with all fields")
        func decodesFullMovie() throws {
            let movie = try JSONDecoder().decode(Movie.self, from: Data(TestFixtures.fullMovie.utf8))

            #expect(movie.id == 603)
            #expect(movie.title == "The Matrix")
            #expect(movie.posterPath == "/matrixPoster.jpg")
            #expect(movie.releaseDate == (try Date("1999-03-31", strategy: Movie.releaseDateStrategy)))
            #expect(movie.voteCount == 25000)
        }

        @Test("The discover envelope decodes")
        func decodesDiscoverEnvelope() throws {
            let response = try JSONDecoder().decode(MovieResponse.self, from: TestFixtures.discoverResponseData)

            #expect(response.page == 1)
            #expect(response.totalPages == 500)
            #expect(response.results.count == 2)
        }

        @Test("A captured real response decodes in full")
        func decodesRealResponse() throws {
            let response = try JSONDecoder().decode(MovieResponse.self, from: MockData.discoverResponseData)

            #expect(response.results.count == 20)
            #expect(response.totalPages == 38020)
            #expect(response.totalResults == 760385)
        }
    }

    @Suite("Networking", .tags(.networking))
    struct Networking {
        @Test("Endpoint builds a complete authorized request")
        func endpointBuildsRequest() throws {
            let endpoint = Endpoint(
                path: "discover/movie",
                queryItems: [URLQueryItem(name: "sort_by", value: "popularity.desc")],
                headers: Endpoint.bearerHeader(token: "abc123")
                    .merging(Endpoint.acceptJSONHeader()) { current, _ in current }
            )
            let request = try endpoint.urlRequest(baseURL: URL(string: "https://api.example.com/3")!)

            #expect(request.url?.absoluteString == "https://api.example.com/3/discover/movie?sort_by=popularity.desc")
            #expect(request.httpMethod == "GET")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc123")
            #expect(request.value(forHTTPHeaderField: "accept") == "application/json")
        }

        @Test("URLSessionNetworkService fetches and decodes a 200 response")
        func serviceFetchesAndDecodes() async throws {
            let service = makeStubbedService(host: "smoke-service.test") { _ in
                (200, MockData.discoverResponseData)
            }

            let response: MovieResponse = try await service.fetch(Endpoint(path: "discover/movie"))
            #expect(response.results.count == 20)
        }

        @Test("MovieClient requests discover with auth and returns movies")
        func clientDiscoversMovies() async throws {
            let client = MovieClient.test(bearerToken: "abc123") { endpoint in
                #expect(endpoint.path == "discover/movie")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "sort_by", value: "popularity.desc")))
                #expect(endpoint.headers["Authorization"] == "Bearer abc123")
                #expect(endpoint.headers["accept"] == "application/json")
                return MockData.discoverResponseData
            }

            let movies = try await client.discoverMovies()
            #expect(movies.count == 20)
            #expect(movies.first?.id == 640146)
        }
    }

    @Suite("View Model", .tags(.viewModel))
    @MainActor
    struct ViewModel {
        @Test("loadMovies reaches .loaded with movies populated")
        func loadMoviesSucceeds() async {
            let viewModel = makeViewModel()

            await viewModel.loadMovies()

            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
            #expect(viewModel.movies.first?.title == "The Matrix")
        }
    }
}
