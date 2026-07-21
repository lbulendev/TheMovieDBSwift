//
//  TestFixtures.swift
//  TheMovieDBSwiftTests
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// Canned TMDB JSON, shaped like real /discover/movie responses.
enum TestFixtures {
    static let fullMovie = """
    {
      "id": 603,
      "title": "The Matrix",
      "poster_path": "/matrixPoster.jpg",
      "backdrop_path": "/matrixBackdrop.jpg",
      "release_date": "1999-03-31",
      "adult": false,
      "original_language": "en",
      "original_title": "The Matrix",
      "overview": "A hacker learns the truth about his reality.",
      "popularity": 85.1,
      "video": false,
      "vote_average": 8.2,
      "vote_count": 25000
    }
    """

    /// TMDB sends null image paths and an empty release_date for
    /// unreleased or sparsely catalogued titles.
    static let movieWithMissingOptionals = """
    {
      "id": 604,
      "title": "Unannounced Sequel",
      "poster_path": null,
      "backdrop_path": null,
      "release_date": "",
      "adult": false,
      "original_language": "en",
      "original_title": "Unannounced Sequel",
      "overview": "",
      "popularity": 1.5,
      "video": false,
      "vote_average": 0.0,
      "vote_count": 0
    }
    """

    static let discoverResponse = """
    {
      "page": 1,
      "results": [\(fullMovie), \(movieWithMissingOptionals)],
      "total_pages": 500,
      "total_results": 10000
    }
    """

    /// A search that matched nothing.
    static let emptySearchResponse = """
    {
      "page": 1,
      "results": [],
      "total_pages": 1,
      "total_results": 0
    }
    """

    /// GET /movie/{id}?append_to_response=credits response: a director plus
    /// a producer in crew, and a cast member with a null profile image.
    static let movieDetailsResponse = """
    {
      "id": 343611,
      "title": "Jack Reacher: Never Go Back",
      "backdrop_path": "/detailBackdrop.jpg",
      "credits": {
        "cast": [
          { "credit_id": "cast-1", "name": "Tom Cruise", "character": "Jack Reacher", "profile_path": "/tomCruise.jpg" },
          { "credit_id": "cast-2", "name": "Cobie Smulders", "character": "Susan Turner", "profile_path": null }
        ],
        "crew": [
          { "name": "Edward Zwick", "job": "Director" },
          { "name": "Herbert W. Gains", "job": "Producer" }
        ]
      }
    }
    """

    /// One /search/multi TV entry (Reacher — the series the movie catalog
    /// can't return).
    static let tvShowResult = """
    {
      "media_type": "tv",
      "backdrop_path": "/reacherSeriesBackdrop.jpg",
      "id": 108978,
      "name": "Reacher",
      "original_language": "en",
      "original_name": "Reacher",
      "overview": "Jack Reacher drifts through the heartland of America.",
      "popularity": 1500.5,
      "poster_path": "/reacherSeriesPoster.jpg",
      "first_air_date": "2022-02-03",
      "vote_average": 8.1,
      "vote_count": 1400
    }
    """

    /// One /search/multi movie entry.
    static let movieResult = """
    {
      "media_type": "movie",
      "id": 343611,
      "title": "Jack Reacher: Never Go Back",
      "poster_path": "/reacherMoviePoster.jpg",
      "backdrop_path": "/reacherMovieBackdrop.jpg",
      "release_date": "2016-10-19",
      "adult": false,
      "original_language": "en",
      "original_title": "Jack Reacher: Never Go Back",
      "overview": "Jack Reacher must uncover the truth behind a major government conspiracy.",
      "popularity": 45.6,
      "video": false,
      "vote_average": 6.1,
      "vote_count": 4500
    }
    """

    /// A mixed /search/multi response: one movie, one TV series, one person.
    /// The person entry must be skipped by the lossy decoder.
    static let multiSearchResponse = """
    {
      "page": 1,
      "results": [
        \(movieResult),
        \(tvShowResult),
        { "media_type": "person", "id": 500, "name": "Tom Cruise", "profile_path": "/tomCruise.jpg" }
      ],
      "total_pages": 1,
      "total_results": 3
    }
    """

    /// /search/multi where every entry is a person or unknown type —
    /// must decode to zero results, not an error.
    static let multiSearchOnlyPeople = """
    {
      "page": 1,
      "results": [
        { "media_type": "person", "id": 500, "name": "Tom Cruise" },
        { "media_type": "hologram", "id": 501, "name": "Future Format" }
      ],
      "total_pages": 1,
      "total_results": 2
    }
    """

    /// GET /tv/{id}?append_to_response=credits response.
    static let tvShowDetailsResponse = """
    {
      "id": 108978,
      "name": "Reacher",
      "backdrop_path": "/reacherSeriesBackdrop.jpg",
      "number_of_seasons": 3,
      "number_of_episodes": 24,
      "created_by": [
        { "name": "Nick Santora" }
      ],
      "credits": {
        "cast": [
          { "credit_id": "tv-cast-1", "name": "Alan Ritchson", "character": "Jack Reacher", "profile_path": "/alanRitchson.jpg" },
          { "credit_id": "tv-cast-2", "name": "Maria Sten", "character": "Frances Neagley", "profile_path": null }
        ],
        "crew": []
      }
    }
    """

    /// A TV entry with null image paths and an empty first air date.
    static let tvShowMissingOptionals = """
    {
      "media_type": "tv",
      "backdrop_path": null,
      "id": 999998,
      "name": "Obscure Series",
      "original_language": "en",
      "original_name": "Obscure Series",
      "overview": "",
      "popularity": 0.5,
      "poster_path": null,
      "first_air_date": "",
      "vote_average": 0.0,
      "vote_count": 0
    }
    """

    /// TV details with no creators, no season/episode counts, and an empty
    /// cast — e.g. sparsely catalogued series.
    static let tvShowDetailsNoCreators = """
    {
      "id": 999998,
      "name": "Obscure Series",
      "backdrop_path": null,
      "created_by": [],
      "credits": {
        "cast": [],
        "crew": []
      }
    }
    """

    /// Details with no credited director and an empty cast — e.g. sparsely
    /// catalogued titles.
    static let movieDetailsNoDirector = """
    {
      "id": 999999,
      "title": "Obscure Short",
      "backdrop_path": null,
      "credits": {
        "cast": [],
        "crew": [
          { "name": "Someone", "job": "Producer" }
        ]
      }
    }
    """

    /// The full movie with its release_date swapped for `releaseDate`.
    static func movieJSON(releaseDate: String) -> String {
        fullMovie.replacingOccurrences(of: "1999-03-31", with: releaseDate)
    }

    static var discoverResponseData: Data {
        Data(discoverResponse.utf8)
    }
}
