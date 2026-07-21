//
//  SanityTests.swift
//  TheMovieDBSwiftTests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation
import Testing
@testable import TheMovieDBSwift

// Contract checks on helpers, defaults, and the test data itself. A failure
// here usually means the scaffolding drifted, not that the product broke.
@Suite("Sanity", .tags(.sanity))
struct SanityTests {

    @Suite("Networking helpers", .tags(.networking))
    struct NetworkingHelpers {
        @Test("bearerHeader formats an Authorization header")
        func bearerHeaderShape() {
            #expect(Endpoint.bearerHeader(token: "xyz") == ["Authorization": "Bearer xyz"])
        }

        @Test("acceptJSONHeader formats an accept header")
        func acceptJSONHeaderShape() {
            #expect(Endpoint.acceptJSONHeader() == ["accept": "application/json"])
        }

        @Test("Endpoint omits the query string when there are no query items")
        func omitsEmptyQueryString() throws {
            let request = try Endpoint(path: "configuration")
                .urlRequest(baseURL: URL(string: "https://api.example.com/3")!)

            #expect(request.url?.absoluteString == "https://api.example.com/3/configuration")
        }

        @Test("Endpoint defaults to GET")
        func defaultsToGET() throws {
            let request = try Endpoint(path: "configuration")
                .urlRequest(baseURL: URL(string: "https://api.example.com/3")!)

            #expect(request.httpMethod == "GET")
        }
    }

    @Suite("Test data integrity", .tags(.decoding))
    struct TestDataIntegrity {
        @Test("MockData's captured response is valid JSON")
        func mockDataIsValidJSON() throws {
            let object = try JSONSerialization.jsonObject(with: MockData.discoverResponseData)
            let dictionary = try #require(object as? [String: Any])
            let results = try #require(dictionary["results"] as? [[String: Any]])
            #expect(results.count == 20)
        }

        @Test("Every MovieExpectation names a movie present in MockData", arguments: MovieExpectation.all)
        func expectationsMatchMockData(expected: MovieExpectation) throws {
            let response = try JSONDecoder().decode(MovieResponse.self, from: MockData.discoverResponseData)
            #expect(response.results.contains { $0.id == expected.id })
        }

        @Test("The sample movie composes image URLs")
        func sampleComposesImageURLs() {
            #expect(Movie.sample.posterURL?.absoluteString == "https://image.tmdb.org/t/p/w500/samplePoster.jpg")
            #expect(Movie.sample.backdropURL?.absoluteString == "https://image.tmdb.org/t/p/w780/sampleBackdrop.jpg")
        }

        @Test("The sample TV show composes image URLs")
        func tvSampleComposesImageURLs() {
            #expect(TVShow.sample.posterURL?.absoluteString == "https://image.tmdb.org/t/p/w500/sampleSeriesPoster.jpg")
            #expect(TVShow.sample.backdropURL?.absoluteString == "https://image.tmdb.org/t/p/w780/sampleSeriesBackdrop.jpg")
        }
    }

    @Suite("Media item accessors", .tags(.decoding))
    struct MediaItemAccessors {
        @Test("A movie item surfaces movie fields")
        func movieAccessors() {
            let item = MediaItem.movie(.sample)

            #expect(item.id == "movie-9999")
            #expect(item.displayTitle == "Sample Movie")
            #expect(item.mediaTypeLabel == "Movie")
            #expect(item.displayDate == Movie.sample.releaseDate)
            #expect(item.posterURL == Movie.sample.posterURL)
        }

        @Test("A TV item surfaces show fields")
        func tvAccessors() {
            let item = MediaItem.tvShow(.sample)

            #expect(item.id == "tv-9999")
            #expect(item.displayTitle == "Sample Series")
            #expect(item.mediaTypeLabel == "TV")
            #expect(item.displayDate == TVShow.sample.firstAirDate)
            #expect(item.posterURL == TVShow.sample.posterURL)
        }
    }

    @Suite("TV details helpers", .tags(.decoding))
    struct TVDetailsHelpers {
        private func decodeDetails() throws -> TVShowDetails {
            try JSONDecoder().decode(TVShowDetails.self, from: Data(TestFixtures.tvShowDetailsResponse.utf8))
        }

        @Test("creators joins created_by names")
        func creatorsJoined() throws {
            let details = try decodeDetails()
            #expect(details.creators == "Nick Santora")
        }

        @Test("seasonsSummary formats season and episode counts")
        func seasonsSummary() throws {
            let details = try decodeDetails()
            #expect(details.seasonsSummary == "3 seasons · 24 episodes")
        }

        @Test("TV details backdrop composes a w780 URL")
        func tvDetailsBackdropURL() throws {
            let details = try decodeDetails()
            #expect(details.backdropURL?.absoluteString == "https://image.tmdb.org/t/p/w780/reacherSeriesBackdrop.jpg")
        }
    }

    @Suite("Details helpers", .tags(.decoding))
    struct DetailsHelpers {
        private func decodeDetails() throws -> MovieDetails {
            try JSONDecoder().decode(MovieDetails.self, from: Data(TestFixtures.movieDetailsResponse.utf8))
        }

        @Test("director picks only Director crew members")
        func directorPicksDirectorJob() throws {
            let details = try decodeDetails()
            #expect(details.director == "Edward Zwick")
        }

        @Test("Cast thumbnails compose w185 profile URLs; null paths stay nil")
        func castProfileURLs() throws {
            let details = try decodeDetails()
            #expect(details.topCast[0].profileURL?.absoluteString == "https://image.tmdb.org/t/p/w185/tomCruise.jpg")
            #expect(details.topCast[1].profileURL == nil)
        }

        @Test("Details backdrop composes a w780 URL")
        func detailsBackdropURL() throws {
            let details = try decodeDetails()
            #expect(details.backdropURL?.absoluteString == "https://image.tmdb.org/t/p/w780/detailBackdrop.jpg")
        }
    }

    @Suite("Natural language parsing", .tags(.networking))
    struct NaturalLanguageParsing {
        private let parser = QueryParser()

        @Test("Plain titles pass through as keyword searches, trimmed")
        func titlePassthrough() {
            #expect(parser.parse("  Jack Reacher  ") == .keyword("Jack Reacher"))
        }

        @Test("Genre words without a browse signal stay title searches")
        func genreWordInTitle() {
            #expect(parser.parse("Last Action Hero") == .keyword("Last Action Hero"))
        }

        @Test("Browse queries with genre and decade become discover plans")
        func browsePlan() {
            var expected = DiscoverFilters()
            expected.genreIDs = [28]
            expected.yearRange = 1990...1999
            #expect(parser.parse("90s action movies") == .discover(expected))
        }
    }

    @Suite("App intent entities", .tags(.viewModel))
    struct AppIntentEntities {
        @Test("A movie item maps to an entity with a namespaced id")
        func movieEntity() {
            let entity = MediaEntity(item: .movie(.sample))

            #expect(entity.id == "movie-9999")
            #expect(entity.title == "Sample Movie")
            #expect(entity.mediaType == "Movie")
            #expect(entity.year == 2024)
            #expect(entity.rating == 7.5)
        }

        @Test("A TV item maps to an entity with a namespaced id")
        func tvEntity() {
            let entity = MediaEntity(item: .tvShow(.sample))

            #expect(entity.id == "tv-9999")
            #expect(entity.title == "Sample Series")
            #expect(entity.mediaType == "TV")
            #expect(entity.year == 2022)
        }

        @Test("Entity ids resolve back to catalog and numeric id")
        func entityIDParsing() {
            #expect(MediaEntityQuery.numericID(from: "movie-603", prefix: "movie-") == 603)
            #expect(MediaEntityQuery.numericID(from: "tv-603", prefix: "movie-") == nil)
            #expect(MediaEntityQuery.numericID(from: "movie-abc", prefix: "movie-") == nil)
        }
    }

    @Suite("Favorite snapshot coding", .tags(.decoding))
    struct FavoriteSnapshotCoding {
        @Test("A movie item round-trips through JSON unchanged")
        func movieRoundTrip() throws {
            let item = MediaItem.movie(.sample)
            let data = try JSONEncoder().encode(item)
            #expect(try JSONDecoder().decode(MediaItem.self, from: data) == item)
        }

        @Test("A TV item round-trips through JSON unchanged")
        func tvRoundTrip() throws {
            let item = MediaItem.tvShow(.sample)
            let data = try JSONEncoder().encode(item)
            #expect(try JSONDecoder().decode(MediaItem.self, from: data) == item)
        }

        @Test("Dates encode back to TMDB's yyyy-MM-dd wire format")
        func wireDateFormat() throws {
            let date = try Date("2024-06-15", strategy: Movie.releaseDateStrategy)
            #expect(Movie.wireDateString(date) == "2024-06-15")
        }
    }

    @Suite("View model defaults", .tags(.viewModel))
    @MainActor
    struct ViewModelDefaults {
        @Test("A fresh view model starts idle and empty")
        func startsIdleAndEmpty() {
            let viewModel = makeViewModel()

            #expect(viewModel.state == .idle)
            #expect(viewModel.movies.isEmpty)
            #expect(viewModel.favoriteItems.isEmpty)
            #expect(viewModel.searchState == .idle)
            #expect(viewModel.searchResults.isEmpty)
            #expect(viewModel.isOnline)
        }
    }

    @Suite("Search gating", .tags(.viewModel))
    @MainActor
    struct SearchGating {
        @Test("canSearch requires a non-blank query")
        func requiresNonBlankQuery() {
            let viewModel = makeViewModel()

            #expect(!viewModel.canSearch)
            viewModel.searchQuery = "   "
            #expect(!viewModel.canSearch)
            viewModel.searchQuery = "Jack Reacher"
            #expect(viewModel.canSearch)
        }

        @Test("search with a blank query is a no-op")
        func blankQueryIsNoOp() async {
            let viewModel = makeViewModel()
            viewModel.searchQuery = "   "

            await viewModel.search()

            #expect(viewModel.searchState == .idle)
            #expect(viewModel.searchResults.isEmpty)
        }

        @Test("clearSearch resets query, results, and state")
        func clearSearchResets() async {
            let viewModel = makeViewModel()
            viewModel.searchQuery = "Matrix"
            await viewModel.search()
            #expect(viewModel.searchState == .results)

            viewModel.clearSearch()

            #expect(viewModel.searchQuery.isEmpty)
            #expect(viewModel.searchResults.isEmpty)
            #expect(viewModel.searchState == .idle)
        }
    }
}
