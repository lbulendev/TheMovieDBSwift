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

    @State private var detailsState: MovieListViewModel.DetailsLoadState = .loading

    private var isFavorite: Bool {
        viewModel.isFavorite(movie)
    }

    // Prefer the details response's backdrop (it can exist when the list
    // payload's was null); fall back to what the list already had.
    private var backdropURL: URL? {
        if case .loaded(let details) = detailsState, let url = details.backdropURL {
            return url
        }
        return movie.backdropURL
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AsyncImage(url: backdropURL) { image in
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

                    creditsSection
                }
                .padding(.horizontal)
            }
        }
        .navigationTitle(movie.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            detailsState = await viewModel.fetchDetails(for: movie)
        }
    }

    @ViewBuilder
    private var creditsSection: some View {
        switch detailsState {
        case .loading:
            ProgressView("Loading credits…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.secondary)
        case .loaded(let details):
            if let director = details.director {
                Text("Director")
                    .font(.headline)
                Text(director)
                    .font(.body)
            }
            if !details.topCast.isEmpty {
                Text("Cast")
                    .font(.headline)
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(details.topCast) { member in
                            CastMemberView(member: member)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}

/// One entry in the horizontal cast rail: circular headshot, name, role.
struct CastMemberView: View {
    let member: MovieDetails.CastMember

    @ScaledMetric(relativeTo: .caption) private var thumbnailSize: CGFloat = 72

    var body: some View {
        VStack(spacing: 6) {
            AsyncImage(url: member.profileURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "person.fill")
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(width: thumbnailSize, height: thumbnailSize)
            .clipShape(Circle())

            Text(member.name)
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.center)
            if let character = member.character, !character.isEmpty {
                Text(character)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(width: 96)
        .accessibilityElement(children: .combine)
    }
}
