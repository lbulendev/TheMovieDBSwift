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
