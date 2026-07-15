//
//  MovieListView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct MovieListView: View {
    let viewModel: MovieListViewModel

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.state {
                case .idle, .loading:
                    ProgressView("Loading movies…")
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
                    List(viewModel.movies) { movie in
                        NavigationLink(value: movie) {
                            MovieRowView(movie: movie, isFavorite: viewModel.isFavorite(movie))
                        }
                    }
                    .listStyle(.plain)
                    .refreshable {
                        await viewModel.loadMovies()
                    }
                }
            }
            .navigationTitle("Popular Movies")
            .navigationDestination(for: Movie.self) { movie in
                MovieDetailView(movie: movie, viewModel: viewModel)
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
