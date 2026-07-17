//
//  MediaEntity.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import AppIntents
import Foundation

/// A search result exposed to the system: Siri, Shortcuts, and Spotlight
/// render it from the display representation.
struct MediaEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Movie or Show")
    static let defaultQuery = MediaEntityQuery()

    /// Namespaced MediaItem id ("movie-603" / "tv-603").
    let id: String
    let title: String
    let mediaType: String
    let year: Int?
    let rating: Double?

    var displayRepresentation: DisplayRepresentation {
        var parts = [mediaType]
        if let year {
            parts.append(String(year))
        }
        if let rating {
            parts.append("★ \(rating.formatted(.number.precision(.fractionLength(1))))")
        }
        return DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(parts.joined(separator: " · "))"
        )
    }

    init(item: MediaItem) {
        id = item.id
        title = item.displayTitle
        mediaType = item.mediaTypeLabel
        year = item.displayDate.map { Calendar.current.component(.year, from: $0) }
        rating = item.voteAverage
    }

    init(movieDetails details: MovieDetails) {
        id = MediaItem.movieKey(details.id)
        title = details.title
        mediaType = "Movie"
        year = nil
        rating = nil
    }

    init(tvShowDetails details: TVShowDetails) {
        id = MediaItem.tvKey(details.id)
        title = details.name
        mediaType = "TV"
        year = nil
        rating = nil
    }
}

/// Resolves entity ids back to entities (required by AppEntity) by fetching
/// details from the matching catalog.
struct MediaEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [MediaEntity] {
        let client = try MovieClient.liveThrowing()
        var entities: [MediaEntity] = []
        for identifier in identifiers {
            if let id = Self.numericID(from: identifier, prefix: "movie-") {
                entities.append(MediaEntity(movieDetails: try await client.movieDetails(id: id)))
            } else if let id = Self.numericID(from: identifier, prefix: "tv-") {
                entities.append(MediaEntity(tvShowDetails: try await client.tvShowDetails(id: id)))
            }
        }
        return entities
    }

    static func numericID(from identifier: String, prefix: String) -> Int? {
        guard identifier.hasPrefix(prefix) else { return nil }
        return Int(identifier.dropFirst(prefix.count))
    }
}
