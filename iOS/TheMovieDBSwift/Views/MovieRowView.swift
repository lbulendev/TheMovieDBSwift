//
//  MovieRowView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

struct MovieRowView: View {
    let movie: Movie
    let isFavorite: Bool

    // Scales the poster with the user's Dynamic Type setting so the row
    // keeps its proportions at accessibility sizes.
    @ScaledMetric(relativeTo: .headline) private var posterWidth: CGFloat = 60

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: movie.posterURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle()
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "film")
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(width: posterWidth, height: posterWidth * 1.5)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(movie.title)
                    .font(.headline)
                    .lineLimit(2)
                if let releaseDate = movie.releaseDate {
                    Text(releaseDate, format: .dateTime.year().month().day())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Label(
                    movie.voteAverage.formatted(.number.precision(.fractionLength(1))),
                    systemImage: "star.fill"
                )
                .font(.caption)
                .foregroundStyle(.orange)
            }

            Spacer(minLength: 0)

            if isFavorite {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.red)
            }
        }
    }
}

#Preview {
    List {
        MovieRowView(movie: .sample, isFavorite: true)
        MovieRowView(movie: .sample, isFavorite: false)
    }
    .listStyle(.plain)
}
