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

    private(set) var movies: [Movie] = []
    private(set) var state: LoadState = .idle
    private(set) var favoriteIDs: Set<Movie.ID>

    /// A transient failure message shown as a banner over an already-loaded
    /// list (e.g. a failed refresh). Auto-clears after `bannerDuration`.
    private(set) var bannerMessage: String?

    private let client: MovieClient
    private let defaults: UserDefaults
    private let bannerDuration: Duration
    @ObservationIgnored private var bannerDismissTask: Task<Void, Never>?
    private static let favoritesKey = "favoriteMovieIDs"

    init(
        client: MovieClient,
        defaults: UserDefaults = .standard,
        bannerDuration: Duration = .seconds(3)
    ) {
        self.client = client
        self.defaults = defaults
        self.bannerDuration = bannerDuration
        favoriteIDs = Set(defaults.array(forKey: Self.favoritesKey) as? [Int] ?? [])
    }

    var favoriteMovies: [Movie] {
        movies.filter { favoriteIDs.contains($0.id) }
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

    func isFavorite(_ movie: Movie) -> Bool {
        favoriteIDs.contains(movie.id)
    }

    func toggleFavorite(_ movie: Movie) {
        if !favoriteIDs.insert(movie.id).inserted {
            favoriteIDs.remove(movie.id)
        }
        defaults.set(Array(favoriteIDs), forKey: Self.favoritesKey)
    }
}
