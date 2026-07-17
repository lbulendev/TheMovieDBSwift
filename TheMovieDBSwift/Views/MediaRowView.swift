//
//  MediaRowView.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import SwiftUI

/// A search-result row: works for movies and TV series, with a badge
/// showing which catalog the result came from.
struct MediaRowView: View {
    let item: MediaItem
    let isFavorite: Bool

    @ScaledMetric(relativeTo: .headline) private var posterWidth: CGFloat = 60

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.posterURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle()
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: item.mediaTypeLabel == "TV" ? "tv" : "film")
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(width: posterWidth, height: posterWidth * 1.5)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(item.displayTitle)
                    .font(.headline)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(item.mediaTypeLabel)
                        .font(.caption2.weight(.semibold))
                        .padding(.vertical, 2)
                        .padding(.horizontal, 6)
                        .background(.tint.opacity(0.15), in: Capsule())
                        .foregroundStyle(.tint)
                    if let date = item.displayDate {
                        Text(date, format: .dateTime.year())
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Label(
                    item.voteAverage.formatted(.number.precision(.fractionLength(1))),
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
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    List {
        MediaRowView(item: .movie(.sample), isFavorite: true)
        MediaRowView(item: .tvShow(.sample), isFavorite: false)
    }
    .listStyle(.plain)
}
#endif
