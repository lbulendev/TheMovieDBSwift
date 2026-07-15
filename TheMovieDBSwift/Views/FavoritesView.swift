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
                if viewModel.favoriteMovies.isEmpty {
                    ContentUnavailableView(
                        "No Favorites Yet",
                        systemImage: "heart",
                        description: Text("Tap “Add to Favorites” on a movie to see it here.")
                    )
                } else {
                    List(viewModel.favoriteMovies) { movie in
                        NavigationLink(value: movie) {
                            MovieRowView(movie: movie, isFavorite: true)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Favorites")
            .navigationDestination(for: Movie.self) { movie in
                MovieDetailView(movie: movie, viewModel: viewModel)
            }
        }
    }
}
