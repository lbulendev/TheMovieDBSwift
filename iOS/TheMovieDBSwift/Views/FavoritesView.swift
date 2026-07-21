//
//  FavoritesView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct FavoritesView: View {
    let viewModel: MovieListViewModel

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.favoriteItems.isEmpty {
                    ContentUnavailableView(
                        String(localized: "no_favorites_title", defaultValue: "No Favorites Yet"),
                        systemImage: "heart",
                        description: Text(String(
                            localized: "no_favorites_message",
                            defaultValue: "Tap “Add to Favorites” on a movie or show to see it here."
                        ))
                    )
                } else {
                    List(viewModel.favoriteItems) { item in
                        NavigationLink(value: item) {
                            MediaRowView(item: item, isFavorite: true)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(Text(String(localized: "favorites_title", defaultValue: "Favorites")))
            .navigationDestination(for: MediaItem.self) { item in
                switch item {
                case .movie(let movie):
                    MovieDetailView(movie: movie, viewModel: viewModel)
                case .tvShow(let show):
                    TVShowDetailView(show: show, viewModel: viewModel)
                }
            }
        }
    }
}
