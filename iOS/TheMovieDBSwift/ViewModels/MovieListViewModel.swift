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
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(message: String)
    }

    enum SearchState: Equatable {
        /// No search active — the popular list is showing.
        case idle
        case searching
        case results
        case noResults(query: String)
        case failed(message: String)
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

    /// A transient failure message shown as a banner over an already-loaded
    /// list (e.g. a failed refresh). Auto-clears after `bannerDuration`.
    private(set) var bannerMessage: String?

    private let client: MovieClient
    private let defaults: UserDefaults
    private let bannerDuration: Duration
    @ObservationIgnored private var bannerDismissTask: Task<Void, Never>?
    private static let favoritesKey = "favoriteItemsV2"
    private static let legacyIDsKey = "favoriteLegacyIDs"
    private static let legacyMediaIDsKey = "favoriteMediaIDs"
    private static let legacyMovieIDsKey = "favoriteMovieIDs"

    init(
        client: MovieClient,
        defaults: UserDefaults = .standard,
        bannerDuration: Duration = .seconds(3)
    ) {
        self.client = client
        self.defaults = defaults
        self.bannerDuration = bannerDuration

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
            hydrateLegacyFavorites(from: movies.map { .movie($0) })
        } catch {
            if movies.isEmpty {
                state = .failed(message: error.localizedDescription)
            } else {
                showTransientError(error.localizedDescription)
            }
        }
    }

    private func showTransientError(_ message: String) {
        bannerDismissTask?.cancel()
        bannerMessage = message
        bannerDismissTask = Task { [weak self, bannerDuration] in
            try? await Task.sleep(for: bannerDuration)
            guard !Task.isCancelled else { return }
            self?.bannerMessage = nil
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
            hydrateLegacyFavorites(from: results)
        } catch {
            searchResults = []
            searchState = .failed(message: error.localizedDescription)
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
        case failed(message: String)
    }

    enum TVDetailsLoadState: Equatable {
        case loading
        case loaded(TVShowDetails)
        case failed(message: String)
    }

    /// Fetches full details (with credits) for a tapped movie. Returned
    /// rather than stored: detail state belongs to the pushed screen, not
    /// the shared list.
    func fetchDetails(for movie: Movie) async -> DetailsLoadState {
        do {
            return .loaded(try await client.movieDetails(id: movie.id))
        } catch {
            return .failed(message: error.localizedDescription)
        }
    }

    /// Fetches series details (with credits) for a tapped TV show.
    func fetchDetails(for show: TVShow) async -> TVDetailsLoadState {
        do {
            return .loaded(try await client.tvShowDetails(id: show.id))
        } catch {
            return .failed(message: error.localizedDescription)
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
