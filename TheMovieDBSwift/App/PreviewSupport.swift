//
//  PreviewSupport.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

#if DEBUG
import Foundation

extension MovieClient {
    /// Serves canned responses so previews render the real UI — including
    /// live poster images — without a TMDB token or network stack.
    static var preview: MovieClient {
        .test { endpoint in
            endpoint.path.hasPrefix("movie/")
                ? PreviewData.movieDetailsData
                : PreviewData.discoverResponseData
        }
    }
}

extension MovieListViewModel {
    @MainActor
    static func preview() -> MovieListViewModel {
        MovieListViewModel(
            client: .preview,
            defaults: UserDefaults(suiteName: "TheMovieDBSwift.previews")!
        )
    }
}

/// A trimmed slice of a real /discover/movie response. Poster and backdrop
/// paths are real TMDB assets so AsyncImage loads actual artwork in previews.
enum PreviewData {
    static let discoverResponse = #"""
    {
      "page": 1,
      "results": [
        {
          "adult": false,
          "backdrop_path": "/8YFL5QQVPy3AgrEQxNYVSgiPEbe.jpg",
          "id": 640146,
          "original_language": "en",
          "original_title": "Ant-Man and the Wasp: Quantumania",
          "overview": "Super-Hero partners Scott Lang and Hope van Dyne find themselves exploring the Quantum Realm and embarking on an adventure that will push them beyond the limits of what they thought possible.",
          "popularity": 9272.643,
          "poster_path": "/ngl2FKBlU4fhbdsrtdom9LVLBXw.jpg",
          "release_date": "2023-02-15",
          "title": "Ant-Man and the Wasp: Quantumania",
          "video": false,
          "vote_average": 6.5,
          "vote_count": 1856
        },
        {
          "adult": false,
          "backdrop_path": "/iJQIbOPm81fPEGKt5BPuZmfnA54.jpg",
          "id": 502356,
          "original_language": "en",
          "original_title": "The Super Mario Bros. Movie",
          "overview": "While working underground to fix a water main, Brooklyn plumbers Mario and Luigi are transported down a mysterious pipe into a magical new world.",
          "popularity": 7212.464,
          "poster_path": "/qNBAXBIQlnOThrVvA6mA2B5ggV6.jpg",
          "release_date": "2023-04-05",
          "title": "The Super Mario Bros. Movie",
          "video": false,
          "vote_average": 7.5,
          "vote_count": 1435
        },
        {
          "adult": false,
          "backdrop_path": "/ovM06PdF3M8wvKb06i4sjW3xoww.jpg",
          "id": 76600,
          "original_language": "en",
          "original_title": "Avatar: The Way of Water",
          "overview": "Set more than a decade after the events of the first film, learn the story of the Sully family, the trouble that follows them, and the battles they fight to stay alive.",
          "popularity": 3471.132,
          "poster_path": "/t6HIqrRAclMCA60NsSmeqe9RmNV.jpg",
          "release_date": "2022-12-14",
          "title": "Avatar: The Way of Water",
          "video": false,
          "vote_average": 7.7,
          "vote_count": 7519
        },
        {
          "adult": false,
          "backdrop_path": "/ouB7hwclG7QI3INoYJHaZL4vOaa.jpg",
          "id": 315162,
          "original_language": "en",
          "original_title": "Puss in Boots: The Last Wish",
          "overview": "Puss in Boots discovers that his passion for adventure has taken its toll: he has burned through eight of his nine lives, and sets out on an epic journey to restore them.",
          "popularity": 1407.152,
          "poster_path": "/kuf6dutpsT0vSVehic3EZIqkOBt.jpg",
          "release_date": "2022-12-07",
          "title": "Puss in Boots: The Last Wish",
          "video": false,
          "vote_average": 8.3,
          "vote_count": 5326
        },
        {
          "adult": false,
          "backdrop_path": "/h8gHn0OzBoaefsYseUByqsmEDMY.jpg",
          "id": 603692,
          "original_language": "en",
          "original_title": "John Wick: Chapter 4",
          "overview": "With the price on his head ever increasing, John Wick uncovers a path to defeating The High Table.",
          "popularity": 1312.743,
          "poster_path": "/vZloFAK7NmvMGKE7VkF5UHaz0I.jpg",
          "release_date": "2023-03-22",
          "title": "John Wick: Chapter 4",
          "video": false,
          "vote_average": 8,
          "vote_count": 1202
        }
      ],
      "total_pages": 38020,
      "total_results": 760385
    }
    """#

    static var discoverResponseData: Data {
        Data(discoverResponse.utf8)
    }

    /// A details-with-credits response served for any movie/{id} request.
    static let movieDetails = #"""
    {
      "id": 640146,
      "title": "Ant-Man and the Wasp: Quantumania",
      "backdrop_path": "/8YFL5QQVPy3AgrEQxNYVSgiPEbe.jpg",
      "credits": {
        "cast": [
          { "credit_id": "preview-cast-1", "name": "Paul Rudd", "character": "Scott Lang", "profile_path": null },
          { "credit_id": "preview-cast-2", "name": "Evangeline Lilly", "character": "Hope van Dyne", "profile_path": null },
          { "credit_id": "preview-cast-3", "name": "Michael Douglas", "character": "Hank Pym", "profile_path": null },
          { "credit_id": "preview-cast-4", "name": "Michelle Pfeiffer", "character": "Janet van Dyne", "profile_path": null }
        ],
        "crew": [
          { "name": "Peyton Reed", "job": "Director" },
          { "name": "Kevin Feige", "job": "Producer" }
        ]
      }
    }
    """#

    static var movieDetailsData: Data {
        Data(movieDetails.utf8)
    }
}
#endif
