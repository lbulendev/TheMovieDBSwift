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

        @Test("A typical TV series decodes with all fields")
        func decodesTVShow() throws {
            let show = try JSONDecoder().decode(TVShow.self, from: Data(TestFixtures.tvShowResult.utf8))

            #expect(show.id == 108978)
            #expect(show.name == "Reacher")
            #expect(show.originalName == "Reacher")
            #expect(show.firstAirDate == (try Date("2022-02-03", strategy: Movie.releaseDateStrategy)))
            #expect(show.voteAverage == 8.1)
            #expect(show.voteCount == 1400)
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

        @Test("MovieClient requests search with the typed query and auth")
        func clientSearchesMovies() async throws {
            let client = MovieClient.test(bearerToken: "abc123") { endpoint in
                #expect(endpoint.path == "search/movie")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "query", value: "Jack Reacher")))
                #expect(endpoint.headers["Authorization"] == "Bearer abc123")
                #expect(endpoint.headers["accept"] == "application/json")
                return MockData.discoverResponseData
            }

            let movies = try await client.searchMovies(query: "Jack Reacher")
            #expect(movies.count == 20)
        }

        @Test("MovieClient multi-search returns movies and TV shows together")
        func clientSearchesAllMedia() async throws {
            let client = MovieClient.test(bearerToken: "abc123") { endpoint in
                #expect(endpoint.path == "search/multi")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "query", value: "Jack Reacher")))
                #expect(endpoint.headers["Authorization"] == "Bearer abc123")
                return Data(TestFixtures.multiSearchResponse.utf8)
            }

            let items = try await client.searchAll(query: "Jack Reacher")

            #expect(items.count == 2)
            guard case .movie(let movie) = items[0], case .tvShow(let show) = items[1] else {
                Issue.record("expected [movie, tvShow], got \(items)")
                return
            }
            #expect(movie.title == "Jack Reacher: Never Go Back")
            #expect(show.name == "Reacher")
        }

        @Test("MovieClient requests TV details with credits appended")
        func clientFetchesTVShowDetails() async throws {
            let client = MovieClient.test(bearerToken: "abc123") { endpoint in
                #expect(endpoint.path == "tv/108978")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "append_to_response", value: "credits")))
                return Data(TestFixtures.tvShowDetailsResponse.utf8)
            }

            let details = try await client.tvShowDetails(id: 108978)

            #expect(details.name == "Reacher")
            #expect(details.numberOfSeasons == 3)
            #expect(details.creators == "Nick Santora")
            #expect(details.topCast.first?.name == "Alan Ritchson")
        }

        @Test("Natural-language browse queries route to filtered discovery")
        func browseQueryRoutesToDiscover() async throws {
            let client = MovieClient.test { endpoint in
                #expect(endpoint.path == "discover/movie")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "with_genres", value: "28")))
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "primary_release_date.gte", value: "1990-01-01")))
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "primary_release_date.lte", value: "1999-12-31")))
                return TestFixtures.discoverResponseData
            }

            let items = try await MediaSearchService(client: client).search(query: "90s action movies")

            #expect(items.count == 2)
            #expect(items.allSatisfy { $0.mediaTypeLabel == "Movie" })
        }

        @Test("Title queries route to multi search")
        func titleQueryRoutesToMultiSearch() async throws {
            let client = MovieClient.test { endpoint in
                #expect(endpoint.path == "search/multi")
                return Data(TestFixtures.multiSearchResponse.utf8)
            }

            let items = try await MediaSearchService(client: client).search(query: "Jack Reacher")

            #expect(items.count == 2)
        }

        @Test("MovieClient requests details with credits appended")
        func clientFetchesMovieDetails() async throws {
            let client = MovieClient.test(bearerToken: "abc123") { endpoint in
                #expect(endpoint.path == "movie/343611")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "append_to_response", value: "credits")))
                #expect(endpoint.headers["Authorization"] == "Bearer abc123")
                return Data(TestFixtures.movieDetailsResponse.utf8)
            }

            let details = try await client.movieDetails(id: 343611)
            #expect(details.title == "Jack Reacher: Never Go Back")
            #expect(details.director == "Edward Zwick")
            #expect(details.topCast.count == 2)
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

        @Test("search reaches .results with mixed movie and TV items")
        func searchSucceeds() async {
            let viewModel = makeViewModel()
            viewModel.searchQuery = "Jack Reacher"

            await viewModel.search()

            #expect(viewModel.searchState == .results)
            #expect(viewModel.searchResults.count == 2)
            #expect(viewModel.searchResults.map(\.mediaTypeLabel) == ["Movie", "TV"])
        }

        @Test("A natural-language browse query reaches .results with movies")
        func nlSearchSucceeds() async {
            let viewModel = makeViewModel()
            viewModel.searchQuery = "90s action movies"

            await viewModel.search()

            #expect(viewModel.searchState == .results)
            #expect(!viewModel.searchResults.isEmpty)
            #expect(viewModel.searchResults.allSatisfy { $0.mediaTypeLabel == "Movie" })
        }

        @Test("Favoriting a movie and a TV show lists both, surviving relaunch")
        func mixedFavoritesListAndPersist() async {
            let defaults = makeIsolatedDefaults()
            let first = makeViewModel(defaults: defaults)
            await first.loadMovies()
            first.searchQuery = "Jack Reacher"
            await first.search()

            first.toggleFavorite(first.movies[0])
            first.toggleFavorite(first.searchResults[1])

            #expect(first.favoriteItems.count == 2)
            #expect(Set(first.favoriteItems.map(\.mediaTypeLabel)) == ["Movie", "TV"])

            // A fresh view model on the same defaults decodes the snapshots —
            // the favorites tab renders both without any list being loaded.
            let second = makeViewModel(defaults: defaults)
            #expect(second.favoriteItems == first.favoriteItems)
        }

        @Test("fetchDetails returns .loaded with director and cast")
        func fetchDetailsSucceeds() async {
            let viewModel = makeViewModel { endpoint in
                endpoint.path.hasPrefix("movie/")
                    ? Data(TestFixtures.movieDetailsResponse.utf8)
                    : TestFixtures.discoverResponseData
            }

            let state = await viewModel.fetchDetails(for: Movie.sample)

            guard case .loaded(let details) = state else {
                Issue.record("expected .loaded, got \(state)")
                return
            }
            #expect(details.director == "Edward Zwick")
            #expect(details.topCast.first?.name == "Tom Cruise")
        }

        @Test("fetchDetails for a TV show returns .loaded with creators and cast")
        func fetchTVDetailsSucceeds() async {
            let viewModel = makeViewModel { endpoint in
                endpoint.path.hasPrefix("tv/")
                    ? Data(TestFixtures.tvShowDetailsResponse.utf8)
                    : TestFixtures.discoverResponseData
            }

            let state = await viewModel.fetchDetails(for: TVShow.sample)

            guard case .loaded(let details) = state else {
                Issue.record("expected .loaded, got \(state)")
                return
            }
            #expect(details.creators == "Nick Santora")
            #expect(details.numberOfSeasons == 3)
            #expect(details.topCast.first?.name == "Alan Ritchson")
        }
    }
}
