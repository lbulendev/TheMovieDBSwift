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

    /// Favorites are keyed by MediaItem id ("movie-603" / "tv-603") because
    /// TMDB movie and TV ids live in separate catalogs and can collide.
    private(set) var favoriteIDs: Set<String>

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
    private static let favoritesKey = "favoriteMediaIDs"
    private static let legacyFavoritesKey = "favoriteMovieIDs"

    init(
        client: MovieClient,
        defaults: UserDefaults = .standard,
        bannerDuration: Duration = .seconds(3)
    ) {
        self.client = client
        self.defaults = defaults
        self.bannerDuration = bannerDuration
        // Migrate pre-TV favorites, which were stored as raw movie ids.
        if let legacyIDs = defaults.array(forKey: Self.legacyFavoritesKey) as? [Int] {
            favoriteIDs = Set(legacyIDs.map { MediaItem.movieKey($0) })
            defaults.set(Array(favoriteIDs), forKey: Self.favoritesKey)
            defaults.removeObject(forKey: Self.legacyFavoritesKey)
        } else {
            favoriteIDs = Set(defaults.array(forKey: Self.favoritesKey) as? [String] ?? [])
        }
    }

    var favoriteMovies: [Movie] {
        movies.filter { favoriteIDs.contains(MediaItem.movieKey($0.id)) }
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
        favoriteIDs.contains(MediaItem.movieKey(movie.id))
    }

    func toggleFavorite(_ movie: Movie) {
        toggleFavorite(key: MediaItem.movieKey(movie.id))
    }

    func isFavorite(_ item: MediaItem) -> Bool {
        favoriteIDs.contains(item.id)
    }

    func toggleFavorite(_ item: MediaItem) {
        toggleFavorite(key: item.id)
    }

    private func toggleFavorite(key: String) {
        if !favoriteIDs.insert(key).inserted {
            favoriteIDs.remove(key)
        }
        defaults.set(Array(favoriteIDs), forKey: Self.favoritesKey)
    }
}
