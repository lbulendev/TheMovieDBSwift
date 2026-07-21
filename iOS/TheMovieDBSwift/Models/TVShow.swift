//
//  TVShow.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// A TV series as returned by /search/tv and /search/multi. TMDB uses
/// different field names than movies: name/first_air_date instead of
/// title/release_date.
struct TVShow: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let posterPath: String?
    let backdropPath: String?
    let firstAirDate: Date?
    let originalLanguage: String
    let originalName: String
    let overview: String
    let popularity: Double
    let voteAverage: Double
    let voteCount: Int

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case posterPath = "poster_path"
        case backdropPath = "backdrop_path"
        case firstAirDate = "first_air_date"
        case originalLanguage = "original_language"
        case originalName = "original_name"
        case overview
        case popularity
        case voteAverage = "vote_average"
        case voteCount = "vote_count"
    }
}

extension TVShow {
    // Same lenient date handling as Movie: TMDB sends "" for unknown dates.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        posterPath = try container.decodeIfPresent(String.self, forKey: .posterPath)
        backdropPath = try container.decodeIfPresent(String.self, forKey: .backdropPath)
        let dateString = try container.decodeIfPresent(String.self, forKey: .firstAirDate)
        firstAirDate = dateString.flatMap { try? Date($0, strategy: Movie.releaseDateStrategy) }
        originalLanguage = try container.decode(String.self, forKey: .originalLanguage)
        originalName = try container.decode(String.self, forKey: .originalName)
        overview = try container.decode(String.self, forKey: .overview)
        popularity = try container.decode(Double.self, forKey: .popularity)
        voteAverage = try container.decode(Double.self, forKey: .voteAverage)
        voteCount = try container.decode(Int.self, forKey: .voteCount)
    }

    var posterURL: URL? {
        TMDBImage.url(path: posterPath, size: "w500")
    }

    var backdropURL: URL? {
        TMDBImage.url(path: backdropPath, size: "w780")
    }
}

// Persisted favorite snapshots re-use the wire format, so encoding must
// mirror init(from:) exactly — including dates as "yyyy-MM-dd" strings.
extension TVShow: Encodable {
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(posterPath, forKey: .posterPath)
        try container.encodeIfPresent(backdropPath, forKey: .backdropPath)
        try container.encodeIfPresent(firstAirDate.map(Movie.wireDateString), forKey: .firstAirDate)
        try container.encode(originalLanguage, forKey: .originalLanguage)
        try container.encode(originalName, forKey: .originalName)
        try container.encode(overview, forKey: .overview)
        try container.encode(popularity, forKey: .popularity)
        try container.encode(voteAverage, forKey: .voteAverage)
        try container.encode(voteCount, forKey: .voteCount)
    }
}

#if DEBUG
extension TVShow {
    // Deliberately shares Movie.sample's numeric id (9999) so tests can
    // prove movie and TV favorites never collide.
    static let sample = TVShow(
        id: 9999,
        name: "Sample Series",
        posterPath: "/sampleSeriesPoster.jpg",
        backdropPath: "/sampleSeriesBackdrop.jpg",
        firstAirDate: try? Date("2022-02-03", strategy: Movie.releaseDateStrategy),
        originalLanguage: "en",
        originalName: "Sample Series",
        overview: "A placeholder series used by previews and tests.",
        popularity: 12.0,
        voteAverage: 8.1,
        voteCount: 456
    )
}
#endif
