//
//  MediaItem.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// One result from /search/multi, discriminated by TMDB's media_type tag.
/// Movie and TV ids live in separate catalogs and can collide (movie 603 and
/// tv 603 are different titles), so identity is namespaced by type.
enum MediaItem: Decodable, Identifiable, Hashable, Sendable {
    case movie(Movie)
    case tvShow(TVShow)

    var id: String {
        switch self {
        case .movie(let movie): Self.movieKey(movie.id)
        case .tvShow(let show): Self.tvKey(show.id)
        }
    }

    static func movieKey(_ id: Int) -> String { "movie-\(id)" }
    static func tvKey(_ id: Int) -> String { "tv-\(id)" }

    private enum TypeKeys: String, CodingKey {
        case mediaType = "media_type"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: TypeKeys.self)
        let type = try container.decode(String.self, forKey: .mediaType)
        switch type {
        case "movie":
            self = .movie(try Movie(from: decoder))
        case "tv":
            self = .tvShow(try TVShow(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .mediaType,
                in: container,
                debugDescription: "Unsupported media_type: \(type)"
            )
        }
    }
}

// Favorite snapshots persist as the same tagged wire shape init(from:)
// reads, so one coding path serves both the network and local storage.
extension MediaItem: Encodable {
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: TypeKeys.self)
        switch self {
        case .movie(let movie):
            try container.encode("movie", forKey: .mediaType)
            try movie.encode(to: encoder)
        case .tvShow(let show):
            try container.encode("tv", forKey: .mediaType)
            try show.encode(to: encoder)
        }
    }
}

extension MediaItem {
    var displayTitle: String {
        switch self {
        case .movie(let movie): movie.title
        case .tvShow(let show): show.name
        }
    }

    /// Release date for movies, first air date for series.
    var displayDate: Date? {
        switch self {
        case .movie(let movie): movie.releaseDate
        case .tvShow(let show): show.firstAirDate
        }
    }

    var posterURL: URL? {
        switch self {
        case .movie(let movie): movie.posterURL
        case .tvShow(let show): show.posterURL
        }
    }

    var voteAverage: Double {
        switch self {
        case .movie(let movie): movie.voteAverage
        case .tvShow(let show): show.voteAverage
        }
    }

    var mediaTypeLabel: String {
        switch self {
        case .movie: "Movie"
        case .tvShow: "TV"
        }
    }
}

/// /search/multi envelope. Decodes leniently: entries that aren't movies or
/// TV shows (people, future media types) are skipped instead of failing the
/// whole response.
struct MultiSearchResponse: Decodable, Sendable {
    let results: [MediaItem]

    private enum CodingKeys: String, CodingKey {
        case results
    }

    private struct Discard: Decodable {}

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var list = try container.nestedUnkeyedContainer(forKey: .results)
        var items: [MediaItem] = []
        while !list.isAtEnd {
            let indexBefore = list.currentIndex
            if let item = try? list.decode(MediaItem.self) {
                items.append(item)
            } else {
                _ = try? list.decode(Discard.self)
            }
            // Defensive: if neither decode advanced (malformed element),
            // bail rather than loop forever.
            if list.currentIndex == indexBefore { break }
        }
        results = items
    }
}
