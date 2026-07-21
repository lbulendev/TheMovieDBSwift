//
//  MovieListViewModel.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation
import Observation

@MainActor
@Observable
final class MovieListViewModel {
    /// The user-presentable category of a failure. The UI maps each case to
    /// a localized message; raw transport errors never reach the screen.
    enum UserErrorKind: Equatable, Sendable {
        case offline
        case server
        case generic

        /// Buckets any thrown error. Unknown errors land in .generic, so
        /// nothing under the hood ever leaks to the user.
        static func classify(_ error: any Error) -> UserErrorKind {
            if let urlError = error as? URLError {
                switch urlError.code {
                case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
                     .internationalRoamingOff, .timedOut, .cannotConnectToHost,
                     .cannotFindHost, .dnsLookupFailed:
                    return .offline
                default:
                    return .generic
                }
            }
            if let networkError = error as? NetworkError {
                switch networkError {
                case .httpError, .invalidResponse, .decodingFailed:
                    return .server
                case .invalidURL:
                    return .generic
                }
            }
            return .generic
        }
    }

    /// A failed request the banner can retry.
    struct FailedRequest: Equatable, Sendable {
        enum Operation: Equatable, Sendable {
            case load
            case search(query: String)
        }

        let kind: UserErrorKind
        let operation: Operation
    }

    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(kind: UserErrorKind)
    }

    enum SearchState: Equatable {
        /// No search active — the popular list is showing.
        case idle
        case searching
        case results
        case noResults(query: String)
        case failed(kind: UserErrorKind)
    }

    private(set) var movies: [Movie] = []
    private(set) var state: LoadState = .idle

    /// Snapshots of favorited items, newest first, persisted as JSON — so the
    /// Favorites tab renders movies AND TV shows without needing them in any
    /// currently loaded list. Ids stay namespaced ("movie-603" / "tv-603")
    /// because TMDB's movie and TV catalogs can collide.
    private(set) var favoriteItems: [MediaItem] = []

    /// Ids favorited before snapshots existed. They can't be rendered in the
    /// tab without a snapshot; hearts still show everywhere, and each one is
    /// promoted to a snapshot when its item next passes through the popular
    /// list or search results.
    private(set) var legacyFavoriteIDs: Set<String> = []

    /// Every favorited id — snapshots plus not-yet-hydrated legacy ids.
    var favoriteIDs: Set<String> {
        Set(favoriteItems.map(\.id)).union(legacyFavoriteIDs)
    }

    var searchQuery = ""
    private(set) var searchState: SearchState = .idle
    private(set) var searchResults: [MediaItem] = []

    /// Mirrors device connectivity (fed by NetworkMonitor from the view
    /// layer); searching is disabled while offline.
    private(set) var isOnline = true

    /// The failed request currently shown as a red banner. Persists until
    /// the user retries successfully or a later request succeeds.
    private(set) var banner: FailedRequest?

    private let client: MovieClient
    private let defaults: UserDefaults
    private static let favoritesKey = "favoriteItemsV2"
    private static let legacyIDsKey = "favoriteLegacyIDs"
    private static let legacyMediaIDsKey = "favoriteMediaIDs"
    private static let legacyMovieIDsKey = "favoriteMovieIDs"

    init(
        client: MovieClient,
        defaults: UserDefaults = .standard
    ) {
        self.client = client
        self.defaults = defaults

        if let data = defaults.data(forKey: Self.favoritesKey),
           let items = try? JSONDecoder().decode([MediaItem].self, from: data) {
            favoriteItems = items
        }

        // Fold both earlier favorite formats into the pending-hydration set:
        // [String] namespaced ids, and the original [Int] movie ids.
        var legacy = Set(defaults.stringArray(forKey: Self.legacyIDsKey) ?? [])
        if let namespacedIDs = defaults.array(forKey: Self.legacyMediaIDsKey) as? [String] {
            legacy.formUnion(namespacedIDs)
            defaults.removeObject(forKey: Self.legacyMediaIDsKey)
        }
        if let movieIDs = defaults.array(forKey: Self.legacyMovieIDsKey) as? [Int] {
            legacy.formUnion(movieIDs.map { MediaItem.movieKey($0) })
            defaults.removeObject(forKey: Self.legacyMovieIDsKey)
        }
        legacy.subtract(favoriteItems.map(\.id))
        legacyFavoriteIDs = legacy
        persistLegacyFavorites()
    }

    func loadMovies() async {
        // Only blank the screen for the initial load; a refresh keeps the
        // current list visible until new results (or an error) arrive.
        if movies.isEmpty {
            state = .loading
        }
        do {
            movies = try await client.discoverMovies()
            state = .loaded
            banner = nil
            hydrateLegacyFavorites(from: movies.map { .movie($0) })
        } catch {
            let kind = UserErrorKind.classify(error)
            if movies.isEmpty {
                state = .failed(kind: kind)
            } else {
                // A failed refresh keeps the loaded list visible.
                state = .loaded
            }
            banner = FailedRequest(kind: kind, operation: .load)
        }
    }

    /// Re-runs whichever request the banner is reporting.
    func retryBanner() async {
        guard let banner else { return }
        switch banner.operation {
        case .load:
            await loadMovies()
        case .search(let query):
            searchQuery = query
            await search()
        }
    }

    // MARK: Search

    var canSearch: Bool {
        isOnline && !trimmedQuery.isEmpty
    }

    private var trimmedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func search() async {
        guard canSearch else { return }
        let query = trimmedQuery
        searchState = .searching
        do {
            // The service parses natural language: browse phrases like
            // "90s action movies" hit /discover, titles hit /search/multi.
            let results = try await MediaSearchService(client: client).search(query: query)
            searchResults = results
            searchState = results.isEmpty ? .noResults(query: query) : .results
            banner = nil
            hydrateLegacyFavorites(from: results)
        } catch {
            let kind = UserErrorKind.classify(error)
            searchResults = []
            searchState = .failed(kind: kind)
            banner = FailedRequest(kind: kind, operation: .search(query: query))
        }
    }

    /// Leaves search mode and returns to the popular list.
    func clearSearch() {
        searchQuery = ""
        searchResults = []
        searchState = .idle
    }

    func updateConnectivity(isOnline: Bool) {
        self.isOnline = isOnline
    }

    // MARK: Details

    enum DetailsLoadState: Equatable {
        case loading
        case loaded(MovieDetails)
        case failed(kind: UserErrorKind)
    }

    enum TVDetailsLoadState: Equatable {
        case loading
        case loaded(TVShowDetails)
        case failed(kind: UserErrorKind)
    }

    /// Fetches full details (with credits) for a tapped movie. Returned
    /// rather than stored: detail state belongs to the pushed screen, not
    /// the shared list.
    func fetchDetails(for movie: Movie) async -> DetailsLoadState {
        do {
            return .loaded(try await client.movieDetails(id: movie.id))
        } catch {
            return .failed(kind: UserErrorKind.classify(error))
        }
    }

    /// Fetches series details (with credits) for a tapped TV show.
    func fetchDetails(for show: TVShow) async -> TVDetailsLoadState {
        do {
            return .loaded(try await client.tvShowDetails(id: show.id))
        } catch {
            return .failed(kind: UserErrorKind.classify(error))
        }
    }

    // MARK: Favorites

    func isFavorite(_ movie: Movie) -> Bool {
        isFavorite(.movie(movie))
    }

    func toggleFavorite(_ movie: Movie) {
        toggleFavorite(.movie(movie))
    }

    func isFavorite(_ item: MediaItem) -> Bool {
        favoriteIDs.contains(item.id)
    }

    func toggleFavorite(_ item: MediaItem) {
        if let index = favoriteItems.firstIndex(where: { $0.id == item.id }) {
            favoriteItems.remove(at: index)
        } else if legacyFavoriteIDs.contains(item.id) {
            // Unfavoriting a legacy heart that never got a snapshot.
            legacyFavoriteIDs.remove(item.id)
            persistLegacyFavorites()
            return
        } else {
            favoriteItems.insert(item, at: 0)
        }
        persistFavorites()
    }

    /// Promotes legacy id-only favorites to renderable snapshots whenever
    /// their items pass through a loaded list.
    private func hydrateLegacyFavorites(from items: [MediaItem]) {
        guard !legacyFavoriteIDs.isEmpty else { return }
        var hydrated = false
        for item in items where legacyFavoriteIDs.contains(item.id) {
            legacyFavoriteIDs.remove(item.id)
            favoriteItems.append(item)
            hydrated = true
        }
        if hydrated {
            persistFavorites()
            persistLegacyFavorites()
        }
    }

    private func persistFavorites() {
        defaults.set(try? JSONEncoder().encode(favoriteItems), forKey: Self.favoritesKey)
    }

    private func persistLegacyFavorites() {
        if legacyFavoriteIDs.isEmpty {
            defaults.removeObject(forKey: Self.legacyIDsKey)
        } else {
            defaults.set(legacyFavoriteIDs.sorted(), forKey: Self.legacyIDsKey)
        }
    }
}
