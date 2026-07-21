//
//  MovieDetails.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// Cast and crew as returned by append_to_response=credits — shared by
/// movie and TV detail responses.
struct Credits: Decodable, Hashable, Sendable {
    let cast: [CastMember]
    let crew: [CrewMember]
}

struct CastMember: Decodable, Identifiable, Hashable, Sendable {
    // credit_id is the unique key — an actor playing two roles appears
    // twice with the same person id, which would break ForEach identity.
    let creditID: String
    let name: String
    let character: String?
    let profilePath: String?

    var id: String { creditID }

    enum CodingKeys: String, CodingKey {
        case creditID = "credit_id"
        case name
        case character
        case profilePath = "profile_path"
    }

    var profileURL: URL? {
        TMDBImage.url(path: profilePath, size: "w185")
    }
}

struct CrewMember: Decodable, Hashable, Sendable {
    let name: String
    let job: String
}

/// GET /movie/{id}?append_to_response=credits — full details plus cast and
/// crew in a single request.
struct MovieDetails: Decodable, Hashable, Sendable {
    let id: Int
    let title: String
    let backdropPath: String?
    let credits: Credits

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case backdropPath = "backdrop_path"
        case credits
    }

    /// The credited director(s), comma-joined; nil when none is listed.
    var director: String? {
        let names = credits.crew.filter { $0.job == "Director" }.map(\.name)
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    /// Top-billed cast for the thumbnail rail.
    var topCast: [CastMember] {
        Array(credits.cast.prefix(10))
    }

    var backdropURL: URL? {
        TMDBImage.url(path: backdropPath, size: "w780")
    }
}
