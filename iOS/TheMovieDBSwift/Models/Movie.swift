//
//  Movie.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

struct Movie: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let posterPath: String?
    let backdropPath: String?
    let releaseDate: Date?
    let adult: Bool
    let originalLanguage: String
    let originalTitle: String
    let overview: String
    let popularity: Double
    let video: Bool
    let voteAverage: Double
    let voteCount: Int

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case posterPath = "poster_path"
        case backdropPath = "backdrop_path"
        case releaseDate = "release_date"
        case adult
        case originalLanguage = "original_language"
        case originalTitle = "original_title"
        case overview
        case popularity
        case video
        case voteAverage = "vote_average"
        case voteCount = "vote_count"
    }
}

extension Movie {
    // TMDB sends "" (not null) for unknown release dates, which would sink a
    // decoder-level date strategy — so the date is decoded leniently by hand.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        posterPath = try container.decodeIfPresent(String.self, forKey: .posterPath)
        backdropPath = try container.decodeIfPresent(String.self, forKey: .backdropPath)
        let dateString = try container.decodeIfPresent(String.self, forKey: .releaseDate)
        releaseDate = dateString.flatMap { try? Date($0, strategy: Movie.releaseDateStrategy) }
        adult = try container.decode(Bool.self, forKey: .adult)
        originalLanguage = try container.decode(String.self, forKey: .originalLanguage)
        originalTitle = try container.decode(String.self, forKey: .originalTitle)
        overview = try container.decode(String.self, forKey: .overview)
        popularity = try container.decode(Double.self, forKey: .popularity)
        video = try container.decode(Bool.self, forKey: .video)
        voteAverage = try container.decode(Double.self, forKey: .voteAverage)
        voteCount = try container.decode(Int.self, forKey: .voteCount)
    }

    static let releaseDateStrategy = Date.ParseStrategy(
        format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)",
        timeZone: .gmt
    )

    /// Formats a date back to TMDB's "yyyy-MM-dd" wire format (GMT, matching
    /// releaseDateStrategy) so persisted snapshots decode with the same
    /// init(from:) that reads network responses.
    static func wireDateString(_ date: Date) -> String {
        date.formatted(.iso8601.year().month().day().dateSeparator(.dash))
    }
}

// Persisted favorite snapshots re-use the wire format, so encoding must
// mirror init(from:) exactly — including dates as "yyyy-MM-dd" strings.
extension Movie: Encodable {
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(posterPath, forKey: .posterPath)
        try container.encodeIfPresent(backdropPath, forKey: .backdropPath)
        try container.encodeIfPresent(releaseDate.map(Movie.wireDateString), forKey: .releaseDate)
        try container.encode(adult, forKey: .adult)
        try container.encode(originalLanguage, forKey: .originalLanguage)
        try container.encode(originalTitle, forKey: .originalTitle)
        try container.encode(overview, forKey: .overview)
        try container.encode(popularity, forKey: .popularity)
        try container.encode(video, forKey: .video)
        try container.encode(voteAverage, forKey: .voteAverage)
        try container.encode(voteCount, forKey: .voteCount)
    }
}

/// Composes full TMDB image URLs from the relative paths the API returns.
enum TMDBImage {
    private static let base = "https://image.tmdb.org/t/p/"

    static func url(path: String?, size: String) -> URL? {
        path.flatMap { URL(string: base + size + $0) }
    }
}

extension Movie {
    var posterURL: URL? {
        TMDBImage.url(path: posterPath, size: "w500")
    }

    var backdropURL: URL? {
        TMDBImage.url(path: backdropPath, size: "w780")
    }
}

struct MovieResponse: Decodable, Hashable, Sendable {
    let page: Int
    let results: [Movie]
    let totalPages: Int
    let totalResults: Int

    enum CodingKeys: String, CodingKey {
        case page
        case results
        case totalPages = "total_pages"
        case totalResults = "total_results"
    }
}

#if DEBUG
extension Movie {
    static let sample = Movie(
        id: 9999,
        title: "Sample Movie",
        posterPath: "/samplePoster.jpg",
        backdropPath: "/sampleBackdrop.jpg",
        releaseDate: try? Date("2024-06-15", strategy: releaseDateStrategy),
        adult: false,
        originalLanguage: "en",
        originalTitle: "Sample Movie",
        overview: "A placeholder movie used by previews and tests.",
        popularity: 42.0,
        video: false,
        voteAverage: 7.5,
        voteCount: 1234
    )
}
#endif
