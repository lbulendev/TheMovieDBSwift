//
//  RegressionTests.swift
//  TheMovieDBSwiftTests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation
import Testing
@testable import TheMovieDBSwift

// Pinned edge cases and past defects. Each test documents the specific
// failure it prevents from coming back.
@Suite("Regression", .tags(.regression))
struct RegressionTests {

    @Suite("Decoding", .tags(.decoding))
    struct Decoding {
        // TMDB sends "" (not null) for unknown release dates; a decoder-level
        // date strategy would throw and drop the whole movie.
        @Test("Unparseable release dates decode as nil, not as failures",
              arguments: ["", "not-a-date"])
        func lenientReleaseDate(raw: String) throws {
            let movie = try JSONDecoder().decode(
                Movie.self,
                from: Data(TestFixtures.movieJSON(releaseDate: raw).utf8)
            )
            #expect(movie.releaseDate == nil)
        }

        // Sparse catalogue entries carry null image paths; the UI must get
        // nil URLs rather than a decode failure or a broken URL.
        @Test("Null image paths decode as nil paths and nil URLs")
        func nullImagePaths() throws {
            let movie = try JSONDecoder().decode(
                Movie.self,
                from: Data(TestFixtures.movieWithMissingOptionals.utf8)
            )

            #expect(movie.posterPath == nil)
            #expect(movie.backdropPath == nil)
            #expect(movie.posterURL == nil)
            #expect(movie.backdropURL == nil)
        }

        // Real responses include keys the model doesn't declare (genre_ids);
        // decoding must ignore them. Pins the movie carrying six of them.
        @Test("Unknown response keys are ignored")
        func ignoresUnknownKeys() throws {
            let response = try JSONDecoder().decode(MovieResponse.self, from: MockData.discoverResponseData)
            let pussInBoots = try #require(response.results.first { $0.id == 315162 })
            #expect(pussInBoots.title == "Puss in Boots: The Last Wish")
        }

        // /search/multi mixes in person entries (and may add new media types);
        // they must be skipped, never fail the whole response.
        @Test("Person and unknown media types are skipped, not fatal")
        func personEntriesSkipped() throws {
            let mixed = try JSONDecoder().decode(
                MultiSearchResponse.self,
                from: Data(TestFixtures.multiSearchResponse.utf8)
            )
            #expect(mixed.results.count == 2)

            let peopleOnly = try JSONDecoder().decode(
                MultiSearchResponse.self,
                from: Data(TestFixtures.multiSearchOnlyPeople.utf8)
            )
            #expect(peopleOnly.results.isEmpty)
        }

        // TV shows use first_air_date with the same empty-string convention
        // as movie release dates.
        @Test("A TV show with an empty first_air_date decodes with nil date")
        func tvShowEmptyAirDate() throws {
            let json = TestFixtures.tvShowResult.replacingOccurrences(of: "2022-02-03", with: "")
            let show = try JSONDecoder().decode(TVShow.self, from: Data(json.utf8))
            #expect(show.firstAirDate == nil)
        }

        // Sparsely catalogued titles have no credited director and an empty
        // cast; the details screen must render, not crash or fail decoding.
        @Test("Details without a director decode with director == nil")
        func detailsWithoutDirector() throws {
            let details = try JSONDecoder().decode(
                MovieDetails.self,
                from: Data(TestFixtures.movieDetailsNoDirector.utf8)
            )

            #expect(details.director == nil)
            #expect(details.topCast.isEmpty)
            #expect(details.backdropURL == nil)
        }

        // TV counterpart: no creators, no season counts, empty cast.
        @Test("TV details without creators decode with creators == nil")
        func tvDetailsWithoutCreators() throws {
            let details = try JSONDecoder().decode(
                TVShowDetails.self,
                from: Data(TestFixtures.tvShowDetailsNoCreators.utf8)
            )

            #expect(details.creators == nil)
            #expect(details.seasonsSummary == nil)
            #expect(details.topCast.isEmpty)
            #expect(details.backdropURL == nil)
        }

        @Test("TV shows with null image paths decode with nil URLs")
        func tvNullImagePaths() throws {
            let show = try JSONDecoder().decode(
                TVShow.self,
                from: Data(TestFixtures.tvShowMissingOptionals.utf8)
            )

            #expect(show.posterURL == nil)
            #expect(show.backdropURL == nil)
            #expect(show.firstAirDate == nil)
        }

        // Field-for-field verification of named movies from the captured
        // response. movie3 pins integer vote_average ("vote_average": 8);
        // movie4 pins non-Latin titles and language codes.
        @Test("Known movies decode field-for-field", arguments: MovieExpectation.all)
        func knownMovieDecodes(expected: MovieExpectation) throws {
            let response = try JSONDecoder().decode(MovieResponse.self, from: MockData.discoverResponseData)
            let movie = try #require(response.results.first { $0.id == expected.id })

            #expect(movie.title == expected.title)
            #expect(movie.originalTitle == expected.originalTitle)
            #expect(movie.originalLanguage == expected.originalLanguage)
            #expect(movie.voteAverage == expected.voteAverage)
            #expect(movie.posterPath == expected.posterPath)
            #expect(movie.releaseDate == (try Date(expected.releaseDate, strategy: Movie.releaseDateStrategy)))
        }
    }

    @Suite("Natural language", .tags(.networking))
    struct NaturalLanguage {
        private let parser = QueryParser()

        // Years inside titles must never become filters ("Blade Runner 2049").
        @Test("Bare years are not treated as release-year filters")
        func bareYearIgnored() {
            #expect(parser.parse("Blade Runner 2049") == .keyword("Blade Runner 2049"))

            guard case .discover(let filters) = parser.parse("best movies 2049") else {
                Issue.record("expected .discover for 'best movies 2049'")
                return
            }
            #expect(filters.releaseYear == nil)
        }

        @Test("Contextual years become release-year filters")
        func contextualYear() {
            guard case .discover(let filters) = parser.parse("action movies from 2023") else {
                Issue.record("expected .discover")
                return
            }
            #expect(filters.releaseYear == 2023)
            #expect(filters.genreIDs == [28])
        }

        struct DecadeCase: Sendable, CustomTestStringConvertible {
            let query: String
            let range: ClosedRange<Int>
            var testDescription: String { query }
        }

        @Test("Decades infer the right century", arguments: [
            DecadeCase(query: "80s movies", range: 1980...1989),
            DecadeCase(query: "20s movies", range: 2020...2029),
            DecadeCase(query: "1990s films", range: 1990...1999),
            DecadeCase(query: "30s movies", range: 1930...1939),
        ])
        func decadeInference(testCase: DecadeCase) {
            guard case .discover(let filters) = parser.parse(testCase.query) else {
                Issue.record("expected .discover for \(testCase.query)")
                return
            }
            #expect(filters.yearRange == testCase.range)
        }

        @Test("Overlapping genre words dedupe to one id")
        func genreDedupe() {
            guard case .discover(let filters) = parser.parse("science fiction sci-fi movies") else {
                Issue.record("expected .discover")
                return
            }
            #expect(filters.genreIDs == [878])
        }

        @Test("Explicit rating thresholds reach the discover request with a vote floor")
        func ratingThreshold() async throws {
            let client = MovieClient.test { endpoint in
                #expect(endpoint.path == "discover/movie")
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "vote_average.gte", value: "8")))
                #expect(endpoint.queryItems.contains(URLQueryItem(name: "vote_count.gte", value: "100")))
                return TestFixtures.discoverResponseData
            }

            _ = try await MediaSearchService(client: client).search(query: "movies rated above 8")
        }

        @Test("'best' queries sort by rating with a quality floor")
        func bestSortsByRating() {
            guard case .discover(let filters) = parser.parse("best action movies") else {
                Issue.record("expected .discover")
                return
            }
            #expect(filters.minRating == 7.0)
            #expect(filters.sortBy == "vote_average.desc")
        }

        // /discover/movie can't serve TV browse queries; they fall back to
        // text search, which finds series by name.
        @Test("TV browse queries fall back to keyword search")
        func tvBrowseFallsBack() {
            #expect(parser.parse("90s tv shows") == .keyword("90s tv shows"))
        }
    }

    @Suite("Networking", .tags(.networking))
    struct Networking {
        @Test("Non-2xx statuses surface as NetworkError.httpError",
              arguments: [401, 404, 500])
        func httpErrorStatuses(status: Int) async {
            let service = makeStubbedService(host: "regression-status-\(status).test") { _ in
                (status, Data())
            }

            do {
                let _: MovieResponse = try await service.fetch(Endpoint(path: "discover/movie"))
                Issue.record("expected fetch to throw")
            } catch let error as NetworkError {
                guard case .httpError(let statusCode) = error else {
                    Issue.record("expected .httpError, got \(error)")
                    return
                }
                #expect(statusCode == status)
            } catch {
                Issue.record("expected NetworkError, got \(error)")
            }
        }

        @Test("Malformed JSON surfaces as NetworkError.decodingFailed")
        func malformedJSON() async {
            let service = makeStubbedService(host: "regression-malformed.test") { _ in
                (200, Data("not json".utf8))
            }

            do {
                let _: MovieResponse = try await service.fetch(Endpoint(path: "discover/movie"))
                Issue.record("expected fetch to throw")
            } catch let error as NetworkError {
                guard case .decodingFailed = error else {
                    Issue.record("expected .decodingFailed, got \(error)")
                    return
                }
            } catch {
                Issue.record("expected NetworkError, got \(error)")
            }
        }

        // URLQueryItem values with spaces must reach TMDB percent-encoded,
        // not raw — a raw space silently truncates the query server-side.
        @Test("Search queries with spaces are percent-encoded in the URL")
        func searchQueryPercentEncoding() throws {
            let endpoint = Endpoint(
                path: "search/movie",
                queryItems: [URLQueryItem(name: "query", value: "Jack Reacher")]
            )
            let request = try endpoint.urlRequest(baseURL: URL(string: "https://api.example.com/3")!)

            #expect(request.url?.absoluteString == "https://api.example.com/3/search/movie?query=Jack%20Reacher")
        }

        @Test("MovieClient propagates service errors unchanged")
        func clientPropagatesErrors() async {
            let client = MovieClient.test { _ in
                throw NetworkError.httpError(statusCode: 503)
            }

            do {
                _ = try await client.discoverMovies()
                Issue.record("expected discoverMovies to throw")
            } catch let error as NetworkError {
                guard case .httpError(let statusCode) = error else {
                    Issue.record("expected .httpError, got \(error)")
                    return
                }
                #expect(statusCode == 503)
            } catch {
                Issue.record("expected NetworkError, got \(error)")
            }
        }
    }

    @Suite("View Model", .tags(.viewModel))
    @MainActor
    struct ViewModel {
        @Test("A failed initial load reaches .failed with a friendly category, movies untouched")
        func failedLoad() async {
            let viewModel = makeViewModel { _ in
                throw NetworkError.httpError(statusCode: 500)
            }

            await viewModel.loadMovies()

            #expect(viewModel.state == .failed(kind: .server))
            #expect(viewModel.movies.isEmpty)
        }

        // A failed refresh used to flip state to .failed, hiding an
        // already-loaded list behind the full-screen error view.
        @Test("A failed refresh keeps the loaded list and raises a retryable banner")
        func failedRefreshKeepsList() async {
            let shouldFail = LockIsolated(false)
            let viewModel = makeViewModel { _ in
                if shouldFail.withValue({ $0 }) {
                    throw NetworkError.httpError(statusCode: 500)
                }
                return TestFixtures.discoverResponseData
            }

            await viewModel.loadMovies()
            #expect(viewModel.state == .loaded)
            #expect(viewModel.banner == nil)

            shouldFail.withValue { $0 = true }
            await viewModel.loadMovies()

            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
            #expect(viewModel.banner == .init(kind: .server, operation: .load))
        }

        @Test("Retrying from the banner re-runs the request and clears it")
        func bannerRetryReloadsAndClears() async {
            let shouldFail = LockIsolated(false)
            let viewModel = makeViewModel { _ in
                if shouldFail.withValue({ $0 }) {
                    throw NetworkError.httpError(statusCode: 500)
                }
                return TestFixtures.discoverResponseData
            }

            shouldFail.withValue { $0 = true }
            await viewModel.loadMovies()
            #expect(viewModel.state == .failed(kind: .server))
            #expect(viewModel.banner != nil)

            shouldFail.withValue { $0 = false }
            await viewModel.retryBanner()

            #expect(viewModel.banner == nil)
            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
        }

        // Connectivity failures must read as "no network", not as a server
        // problem — and raw error text must never reach a state.
        @Test("Connectivity failures classify as the offline category")
        func offlineErrorsClassify() async {
            let viewModel = makeViewModel { _ in
                throw URLError(.notConnectedToInternet)
            }

            await viewModel.loadMovies()

            #expect(viewModel.state == .failed(kind: .offline))
            #expect(viewModel.banner?.kind == .offline)
        }

        // Anything unrecognized buckets into .generic — the catch-all that
        // keeps under-the-hood errors off the screen.
        @Test("Unknown errors classify as the generic category")
        func unknownErrorsClassifyAsGeneric() async {
            struct MysteryError: Error {}
            let viewModel = makeViewModel { _ in throw MysteryError() }

            await viewModel.loadMovies()

            #expect(viewModel.state == .failed(kind: .generic))
            #expect(viewModel.banner?.kind == .generic)
        }

        // The 2017 app saved movie.adult into the favorite field, so
        // favoriting never actually worked. Pin the round trip.
        @Test("Toggling a favorite adds it, toggling again removes it")
        func favoriteToggleRoundTrip() async {
            let viewModel = makeViewModel()
            await viewModel.loadMovies()
            let movie = viewModel.movies[0]

            #expect(!viewModel.isFavorite(movie))

            viewModel.toggleFavorite(movie)
            #expect(viewModel.isFavorite(movie))
            #expect(viewModel.favoriteItems == [.movie(movie)])

            viewModel.toggleFavorite(movie)
            #expect(!viewModel.isFavorite(movie))
            #expect(viewModel.favoriteItems.isEmpty)
        }

        @Test("A search with no matches reaches .noResults carrying the query")
        func searchNoResults() async {
            let viewModel = makeViewModel { endpoint in
                endpoint.path == "search/multi"
                    ? Data(TestFixtures.emptySearchResponse.utf8)
                    : TestFixtures.discoverResponseData
            }
            viewModel.searchQuery = "zzzz no such movie"

            await viewModel.search()

            #expect(viewModel.searchState == .noResults(query: "zzzz no such movie"))
            #expect(viewModel.searchResults.isEmpty)
        }

        @Test("A failed search reaches .failed and leaves the popular list untouched")
        func searchFailureKeepsPopularList() async {
            let viewModel = makeViewModel { endpoint in
                if endpoint.path == "search/multi" {
                    throw NetworkError.httpError(statusCode: 500)
                }
                return TestFixtures.discoverResponseData
            }
            await viewModel.loadMovies()
            viewModel.searchQuery = "Matrix"

            await viewModel.search()

            #expect(viewModel.searchState == .failed(kind: .server))
            #expect(viewModel.banner == .init(kind: .server, operation: .search(query: "Matrix")))
            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
        }

        // Requirement: with no network, the search button must be disabled
        // and a search attempt must be a no-op.
        @Test("Going offline disables search; coming back online re-enables it")
        func offlineDisablesSearch() async {
            let viewModel = makeViewModel()
            viewModel.searchQuery = "Matrix"
            #expect(viewModel.canSearch)

            viewModel.updateConnectivity(isOnline: false)
            #expect(!viewModel.canSearch)

            await viewModel.search()
            #expect(viewModel.searchState == .idle)

            viewModel.updateConnectivity(isOnline: true)
            #expect(viewModel.canSearch)
        }

        @Test("A failed details fetch returns .failed and leaves the list untouched")
        func detailsFailureKeepsList() async {
            let viewModel = makeViewModel { endpoint in
                if endpoint.path.hasPrefix("movie/") {
                    throw NetworkError.httpError(statusCode: 500)
                }
                return TestFixtures.discoverResponseData
            }
            await viewModel.loadMovies()

            let state = await viewModel.fetchDetails(for: viewModel.movies[0])

            #expect(state == .failed(kind: .server))
            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
        }

        // TMDB movie and TV ids are separate catalogs that can collide —
        // Movie.sample and TVShow.sample deliberately share id 9999.
        @Test("Favoriting a movie never favorites a TV show with the same id")
        func favoriteIDsDoNotCollideAcrossCatalogs() {
            let viewModel = makeViewModel()
            let movieItem = MediaItem.movie(.sample)
            let tvItem = MediaItem.tvShow(.sample)

            viewModel.toggleFavorite(movieItem)

            #expect(viewModel.isFavorite(movieItem))
            #expect(!viewModel.isFavorite(tvItem))

            viewModel.toggleFavorite(tvItem)
            viewModel.toggleFavorite(movieItem)

            #expect(!viewModel.isFavorite(movieItem))
            #expect(viewModel.isFavorite(tvItem))
        }

        // Favorites stored before snapshots were id-only (two generations:
        // raw [Int] movie ids, then namespaced [String] ids). Hearts must
        // survive immediately; snapshots hydrate when the item next appears.
        @Test("Legacy movie-id favorites keep hearts and hydrate from the popular list")
        func legacyFavoritesMigrate() async {
            let defaults = makeIsolatedDefaults()
            defaults.set([9999, 603], forKey: "favoriteMovieIDs")

            let viewModel = makeViewModel(defaults: defaults)

            // Hearts show before any snapshot exists; the tab is still empty.
            #expect(viewModel.isFavorite(Movie.sample))
            #expect(viewModel.favoriteIDs == ["movie-9999", "movie-603"])
            #expect(viewModel.favoriteItems.isEmpty)
            #expect(defaults.object(forKey: "favoriteMovieIDs") == nil)

            // The popular list contains movie 603 — loading it promotes the
            // legacy id to a renderable snapshot; 9999 stays pending.
            await viewModel.loadMovies()

            #expect(viewModel.favoriteItems.map(\.id) == ["movie-603"])
            #expect(viewModel.legacyFavoriteIDs == ["movie-9999"])
            #expect(viewModel.isFavorite(Movie.sample))
        }

        @Test("Legacy namespaced favorites keep hearts and hydrate from search results")
        func legacyNamespacedFavoritesMigrate() async {
            let defaults = makeIsolatedDefaults()
            defaults.set(["tv-108978"], forKey: "favoriteMediaIDs")

            let viewModel = makeViewModel(defaults: defaults)
            #expect(viewModel.favoriteIDs == ["tv-108978"])
            #expect(viewModel.favoriteItems.isEmpty)
            #expect(defaults.object(forKey: "favoriteMediaIDs") == nil)

            // The multi-search fixture contains the Reacher series (108978).
            viewModel.searchQuery = "Reacher"
            await viewModel.search()

            #expect(viewModel.favoriteItems.map(\.id) == ["tv-108978"])
            #expect(viewModel.legacyFavoriteIDs.isEmpty)
        }

        // The reported bug: a TV show favorited from search results vanished
        // from the Favorites tab because only loaded movies were rendered.
        @Test("A TV favorite stays in the favorites list after clearing search")
        func tvFavoriteSurvivesClearSearch() async {
            let viewModel = makeViewModel()
            viewModel.searchQuery = "Jack Reacher"
            await viewModel.search()
            let tvItem = viewModel.searchResults[1]
            #expect(tvItem.mediaTypeLabel == "TV")

            viewModel.toggleFavorite(tvItem)
            viewModel.clearSearch()

            #expect(viewModel.favoriteItems == [tvItem])
            #expect(viewModel.isFavorite(tvItem))
        }

        // Snapshots persist in wire format; optional fields and nil dates
        // must survive the encode → decode round trip.
        @Test("Favorite snapshots round-trip nil image paths and dates")
        func snapshotRoundTripPreservesNilFields() throws {
            let sparse = try JSONDecoder().decode(
                Movie.self,
                from: Data(TestFixtures.movieWithMissingOptionals.utf8)
            )
            let item = MediaItem.movie(sparse)

            let data = try JSONEncoder().encode([item])
            let decoded = try JSONDecoder().decode([MediaItem].self, from: data)

            #expect(decoded == [item])
        }

        @Test("Favorites list orders newest first")
        func favoritesOrderNewestFirst() {
            let viewModel = makeViewModel()
            let movieItem = MediaItem.movie(.sample)
            let tvItem = MediaItem.tvShow(.sample)

            viewModel.toggleFavorite(movieItem)
            viewModel.toggleFavorite(tvItem)

            #expect(viewModel.favoriteItems == [tvItem, movieItem])
        }

        @Test("A failed TV details fetch returns .failed and leaves the list untouched")
        func tvDetailsFailureKeepsList() async {
            let viewModel = makeViewModel { endpoint in
                if endpoint.path.hasPrefix("tv/") {
                    throw NetworkError.httpError(statusCode: 500)
                }
                return TestFixtures.discoverResponseData
            }
            await viewModel.loadMovies()

            let state = await viewModel.fetchDetails(for: TVShow.sample)

            #expect(state == .failed(kind: .server))
            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
        }

        @Test("Favorites persist across view model instances")
        func favoritesPersist() async {
            let defaults = makeIsolatedDefaults()

            let first = makeViewModel(defaults: defaults)
            await first.loadMovies()
            first.toggleFavorite(first.movies[0])

            let second = makeViewModel(defaults: defaults)
            await second.loadMovies()

            #expect(second.isFavorite(second.movies[0]))
            #expect(!second.isFavorite(second.movies[1]))
        }
    }
}
