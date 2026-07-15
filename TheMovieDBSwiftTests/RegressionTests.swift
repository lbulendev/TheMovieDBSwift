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
        @Test("A failed initial load reaches .failed with a message, movies untouched")
        func failedLoad() async {
            let viewModel = makeViewModel { _ in
                throw NetworkError.httpError(statusCode: 500)
            }

            await viewModel.loadMovies()

            guard case .failed(let message) = viewModel.state else {
                Issue.record("expected .failed, got \(viewModel.state)")
                return
            }
            #expect(!message.isEmpty)
            #expect(viewModel.movies.isEmpty)
        }

        // A failed refresh used to flip state to .failed, hiding an
        // already-loaded list behind the full-screen error view.
        @Test("A failed refresh keeps the loaded list and raises a banner")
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
            #expect(viewModel.bannerMessage == nil)

            shouldFail.withValue { $0 = true }
            await viewModel.loadMovies()

            #expect(viewModel.state == .loaded)
            #expect(viewModel.movies.count == 2)
            #expect(viewModel.bannerMessage != nil)
        }

        @Test("The failure banner clears itself after its duration")
        func bannerAutoClears() async throws {
            let shouldFail = LockIsolated(false)
            let viewModel = makeViewModel(bannerDuration: .milliseconds(50)) { _ in
                if shouldFail.withValue({ $0 }) {
                    throw NetworkError.httpError(statusCode: 500)
                }
                return TestFixtures.discoverResponseData
            }

            await viewModel.loadMovies()
            shouldFail.withValue { $0 = true }
            await viewModel.loadMovies()
            #expect(viewModel.bannerMessage != nil)

            try await Task.sleep(for: .milliseconds(500))
            #expect(viewModel.bannerMessage == nil)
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
            #expect(viewModel.favoriteMovies == [movie])

            viewModel.toggleFavorite(movie)
            #expect(!viewModel.isFavorite(movie))
            #expect(viewModel.favoriteMovies.isEmpty)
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
