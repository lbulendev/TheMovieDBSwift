//
//  TVShowDetails.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// GET /tv/{id}?append_to_response=credits. TV shows credit creators
/// (created_by) rather than a director, and carry season/episode counts.
struct TVShowDetails: Decodable, Hashable, Sendable {
    let id: Int
    let name: String
    let backdropPath: String?
    let numberOfSeasons: Int?
    let numberOfEpisodes: Int?
    let createdBy: [Creator]
    let credits: Credits

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case backdropPath = "backdrop_path"
        case numberOfSeasons = "number_of_seasons"
        case numberOfEpisodes = "number_of_episodes"
        case createdBy = "created_by"
        case credits
    }

    struct Creator: Decodable, Hashable, Sendable {
        let name: String
    }

    /// The show's creator(s), comma-joined; nil when none is listed.
    var creators: String? {
        let names = createdBy.map(\.name)
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    /// "3 seasons · 24 episodes" — omitting whichever counts are missing.
    var seasonsSummary: String? {
        var parts: [String] = []
        if let seasons = numberOfSeasons {
            parts.append(seasons == 1 ? "1 season" : "\(seasons) seasons")
        }
        if let episodes = numberOfEpisodes {
            parts.append(episodes == 1 ? "1 episode" : "\(episodes) episodes")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Top-billed cast for the thumbnail rail.
    var topCast: [CastMember] {
        Array(credits.cast.prefix(10))
    }

    var backdropURL: URL? {
        TMDBImage.url(path: backdropPath, size: "w780")
    }
}
