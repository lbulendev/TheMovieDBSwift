//
//  MovieDetailView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct MovieDetailView: View {
    let movie: Movie
    let viewModel: MovieListViewModel

    private var isFavorite: Bool {
        viewModel.isFavorite(movie)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AsyncImage(url: movie.backdropURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } placeholder: {
                    Rectangle()
                        .fill(.quaternary)
                        .aspectRatio(16 / 9, contentMode: .fit)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text(movie.title)
                        .font(.largeTitle.bold())
                    if movie.originalTitle != movie.title {
                        Text(movie.originalTitle)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 16) {
                        if let releaseDate = movie.releaseDate {
                            Label(
                                releaseDate.formatted(date: .abbreviated, time: .omitted),
                                systemImage: "calendar"
                            )
                        }
                        Label(
                            "\(movie.voteAverage.formatted(.number.precision(.fractionLength(1)))) (\(movie.voteCount))",
                            systemImage: "star.fill"
                        )
                        Label(movie.originalLanguage.uppercased(), systemImage: "globe")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    Button {
                        viewModel.toggleFavorite(movie)
                    } label: {
                        Label(
                            isFavorite ? "Remove from Favorites" : "Add to Favorites",
                            systemImage: isFavorite ? "heart.slash" : "heart.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Text("Overview")
                        .font(.headline)
                    Text(movie.overview.isEmpty ? "No overview available." : movie.overview)
                        .font(.body)
                }
                .padding(.horizontal)
            }
        }
        .navigationTitle(movie.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
