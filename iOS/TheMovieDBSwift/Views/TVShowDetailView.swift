//
//  TVShowDetailView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct TVShowDetailView: View {
    let show: TVShow
    let viewModel: MovieListViewModel

    @State private var detailsState: MovieListViewModel.TVDetailsLoadState = .loading

    private var mediaItem: MediaItem { .tvShow(show) }

    private var isFavorite: Bool {
        viewModel.isFavorite(mediaItem)
    }

    private var backdropURL: URL? {
        if case .loaded(let details) = detailsState, let url = details.backdropURL {
            return url
        }
        return show.backdropURL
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
                    Text(show.name)
                        .font(.largeTitle.bold())
                    if show.originalName != show.name {
                        Text(show.originalName)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 16) {
                        if let firstAirDate = show.firstAirDate {
                            Label(
                                firstAirDate.formatted(date: .abbreviated, time: .omitted),
                                systemImage: "calendar"
                            )
                        }
                        Label(
                            "\(show.voteAverage.formatted(.number.precision(.fractionLength(1)))) (\(show.voteCount))",
                            systemImage: "star.fill"
                        )
                        Label(show.originalLanguage.uppercased(), systemImage: "globe")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    if case .loaded(let details) = detailsState,
                       let summary = details.seasonsSummary {
                        Label(summary, systemImage: "tv")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        viewModel.toggleFavorite(mediaItem)
                    } label: {
                        Label(
                            isFavorite
                                ? String(localized: "remove_from_favorites", defaultValue: "Remove from Favorites")
                                : String(localized: "add_to_favorites", defaultValue: "Add to Favorites"),
                            systemImage: isFavorite ? "heart.slash" : "heart.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Text(String(localized: "overview", defaultValue: "Overview"))
                        .font(.headline)
                    // The fallback is a localizable literal; real overview
                    // text is API data and renders verbatim.
                    Text(show.overview.isEmpty
                        ? String(localized: "no_overview", defaultValue: "No overview available.")
                        : show.overview)
                        .font(.body)

                    creditsSection
                }
                .padding(.horizontal)
            }
        }
        .navigationTitle(show.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            detailsState = await viewModel.fetchDetails(for: show)
        }
    }

    @ViewBuilder
    private var creditsSection: some View {
        switch detailsState {
        case .loading:
            ProgressView(String(localized: "loading_credits", defaultValue: "Loading credits…"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        case .failed(let kind):
            Label(kind.message, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button(String(localized: "try_again", defaultValue: "Try Again")) {
                detailsState = .loading
                Task { detailsState = await viewModel.fetchDetails(for: show) }
            }
            .font(.footnote.weight(.semibold))
        case .loaded(let details):
            if let creators = details.creators {
                Text(String(localized: "created_by", defaultValue: "Created By"))
                    .font(.headline)
                Text(creators)
                    .font(.body)
            }
            if !details.topCast.isEmpty {
                Text(String(localized: "cast", defaultValue: "Cast"))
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
