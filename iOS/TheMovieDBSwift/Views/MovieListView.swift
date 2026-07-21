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
            .navigationTitle(viewModel.searchState == .idle ? "Popular Movies" : "Search")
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
                if let message = viewModel.bannerMessage {
                    ErrorBanner(message: message)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: viewModel.bannerMessage)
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
                TextField("Search movies", text: $viewModel.searchQuery)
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
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

            Button("Search", action: startSearch)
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
            ProgressView("Searching…")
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
                Label("No Results Found", systemImage: "magnifyingglass")
            } description: {
                Text("No results found in search for “\(query)”.")
            } actions: {
                Button("Back to Popular Movies") {
                    viewModel.clearSearch()
                }
                .buttonStyle(.borderedProminent)
                Button("New Search") {
                    viewModel.clearSearch()
                    searchFieldFocused = true
                }
            }
        case .failed(let message):
            ContentUnavailableView {
                Label("Search Failed", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") {
                    startSearch()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.canSearch)
                Button("Back to Popular Movies") {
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
            ProgressView("Loading movies…")
            Spacer()
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't Load Movies", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Retry") {
                    Task { await viewModel.loadMovies() }
                }
                .buttonStyle(.borderedProminent)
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

/// A transient failure notice shown over content that is still valid —
/// the list stays put; only the banner comes and goes.
struct ErrorBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.red, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)
            .accessibilityElement(children: .combine)
    }
}
