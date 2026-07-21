//
//  MovieListView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct MovieListView: View {
    @Bindable var viewModel: MovieListViewModel
    @FocusState private var searchFieldFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                content
            }
            .navigationTitle(
                viewModel.searchState == .idle
                    ? Text(String(localized: "popular_movies_title", defaultValue: "Popular Movies"))
                    : Text(String(localized: "search_title", defaultValue: "Search"))
            )
            .navigationDestination(for: Movie.self) { movie in
                MovieDetailView(movie: movie, viewModel: viewModel)
            }
            .navigationDestination(for: MediaItem.self) { item in
                switch item {
                case .movie(let movie):
                    MovieDetailView(movie: movie, viewModel: viewModel)
                case .tvShow(let show):
                    TVShowDetailView(show: show, viewModel: viewModel)
                }
            }
            .overlay(alignment: .top) {
                if let banner = viewModel.banner {
                    ErrorBanner(kind: banner.kind) {
                        Task { await viewModel.retryBanner() }
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: viewModel.banner)
        }
        .task {
            if viewModel.state == .idle {
                await viewModel.loadMovies()
            }
        }
        .task {
            for await isOnline in NetworkMonitor.connectivityUpdates() {
                viewModel.updateConnectivity(isOnline: isOnline)
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(
                    String(localized: "search_placeholder", defaultValue: "Search movies"),
                    text: $viewModel.searchQuery
                )
                    .focused($searchFieldFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit(startSearch)
                if !viewModel.searchQuery.isEmpty {
                    Button {
                        viewModel.clearSearch()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(String(localized: "clear_search", defaultValue: "Clear search"))
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

            Button(String(localized: "search_button", defaultValue: "Search"), action: startSearch)
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.canSearch)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private func startSearch() {
        guard viewModel.canSearch else { return }
        searchFieldFocused = false
        Task { await viewModel.search() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.searchState {
        case .idle:
            popularContent
        case .searching:
            Spacer()
            ProgressView(String(localized: "searching", defaultValue: "Searching…"))
            Spacer()
        case .results:
            List(viewModel.searchResults) { item in
                NavigationLink(value: item) {
                    MediaRowView(item: item, isFavorite: viewModel.isFavorite(item))
                }
            }
            .listStyle(.plain)
        case .noResults(let query):
            ContentUnavailableView {
                Label(String(localized: "no_results_title", defaultValue: "No Results Found"), systemImage: "magnifyingglass")
            } description: {
                Text(String(
                    localized: "no_results_message",
                    defaultValue: "No results found in search for “\(query)”."
                ))
            } actions: {
                Button(String(localized: "back_to_popular", defaultValue: "Back to Popular Movies")) {
                    viewModel.clearSearch()
                }
                .buttonStyle(.borderedProminent)
                Button(String(localized: "new_search", defaultValue: "New Search")) {
                    viewModel.clearSearch()
                    searchFieldFocused = true
                }
            }
        case .failed(let kind):
            // The banner above carries the message and Retry; this is the
            // neutral backdrop plus a way back to browsing.
            ContentUnavailableView {
                Label(String(localized: "search_failed_title", defaultValue: "Search Failed"), systemImage: "wifi.exclamationmark")
            } description: {
                Text(kind.message)
            } actions: {
                Button(String(localized: "back_to_popular", defaultValue: "Back to Popular Movies")) {
                    viewModel.clearSearch()
                }
            }
        }
    }

    @ViewBuilder
    private var popularContent: some View {
        switch viewModel.state {
        case .idle, .loading:
            Spacer()
            ProgressView(String(localized: "loading_movies", defaultValue: "Loading movies…"))
            Spacer()
        case .failed(let kind):
            // The banner above carries the message and Retry.
            ContentUnavailableView {
                Label(String(localized: "load_failed_title", defaultValue: "Couldn't Load Movies"), systemImage: "wifi.exclamationmark")
            } description: {
                Text(kind.message)
            }
        case .loaded:
            movieList(viewModel.movies)
                .refreshable {
                    await viewModel.loadMovies()
                }
        }
    }

    private func movieList(_ movies: [Movie]) -> some View {
        List(movies) { movie in
            NavigationLink(value: movie) {
                MovieRowView(movie: movie, isFavorite: viewModel.isFavorite(movie))
            }
        }
        .listStyle(.plain)
    }
}

/// Maps error categories to the localized copy users see. Raw error text
/// never renders; every failure funnels through one of these three strings.
extension MovieListViewModel.UserErrorKind {
    var message: String {
        switch self {
        case .offline:
            String(localized: "error_offline", defaultValue: "No network connection.")
        case .server:
            String(localized: "error_server", defaultValue: "Server error. Please try again.")
        case .generic:
            String(localized: "error_generic", defaultValue: "Something went wrong. Please try again.")
        }
    }
}

/// The single error surface: a red banner with the friendly message and a
/// Retry button that re-runs the failed request. Persists until retried
/// successfully or a later request succeeds.
struct ErrorBanner: View {
    let kind: MovieListViewModel.UserErrorKind
    let retry: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Label(kind.message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(String(localized: "retry", defaultValue: "Retry"), action: retry)
                .font(.subheadline.weight(.bold))
                .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .background(.red, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
        .accessibilityElement(children: .contain)
    }
}
