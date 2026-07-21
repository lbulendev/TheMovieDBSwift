//
//  QueryParser.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// How a user's query should be executed.
enum SearchPlan: Equatable, Sendable {
    /// Plain title text → /search/multi.
    case keyword(String)
    /// A browse-style query ("90s action movies") → /discover/movie.
    case discover(DiscoverFilters)
}

/// Structured filters for /discover/movie.
struct DiscoverFilters: Equatable, Sendable {
    var genreIDs: [Int] = []
    var releaseYear: Int?
    var yearRange: ClosedRange<Int>?
    var minRating: Double?
    var sortBy: String = "popularity.desc"
}

/// Deterministic natural-language query parsing: maps phrases like
/// "highly rated 90s sci-fi movies" onto TMDB discover filters.
///
/// Rules are intentionally conservative — a query only becomes a discover
/// plan when it contains a browse signal ("movies", "films", "best", …), so
/// titles that happen to contain genre words ("Last Action Hero") or years
/// ("Blade Runner 2049") still search as titles. An on-device LLM parser
/// (Foundation Models, iOS 26+) can replace this behind the same SearchPlan
/// seam when the deployment target allows it.
struct QueryParser: Sendable {
    /// TMDB movie genre ids.
    static let genreIDs: [String: Int] = [
        "action": 28,
        "adventure": 12,
        "animation": 16,
        "animated": 16,
        "comedy": 35,
        "crime": 80,
        "documentary": 99,
        "drama": 18,
        "family": 10751,
        "fantasy": 14,
        "history": 36,
        "horror": 27,
        "music": 10402,
        "mystery": 9648,
        "romance": 10749,
        "romantic": 10749,
        "sci-fi": 878,
        "science fiction": 878,
        "thriller": 53,
        "war": 10752,
        "western": 37,
    ]

    private static let browseSignals = [
        "movie", "movies", "film", "films", "best", "top rated", "highly rated",
    ]

    /// TV browse queries fall back to keyword search: /discover/movie can't
    /// serve them, and /search/multi finds series by text just fine.
    private static let tvSignals = ["tv", "series", "show", "shows"]

    func parse(_ rawQuery: String) -> SearchPlan {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = trimmed.lowercased()

        let isBrowseQuery = Self.browseSignals.contains { query.contains($0) }
        let mentionsTV = Self.tvSignals.contains { word in
            query.split(whereSeparator: { !$0.isLetter }).contains(Substring(word))
        }
        guard isBrowseQuery, !mentionsTV else {
            return .keyword(trimmed)
        }

        var filters = DiscoverFilters()

        // Decade: "90s", "1990s". Bare decades ≥ 30s read as 19xx, below as 20xx.
        if let match = query.firstMatch(of: #/\b(?<century>19|20)?(?<decade>\d0)s\b/#) {
            let decade = Int(match.decade)!
            let century = match.century.map { Int($0)! * 100 } ?? (decade >= 30 ? 1900 : 2000)
            let start = century + decade
            filters.yearRange = start...(start + 9)
        }
        // Exact year only with filter context ("from 2023") — a bare number
        // is more likely part of a title.
        else if let match = query.firstMatch(of: #/\b(?:from|in|released in|of)\s+(?<year>(?:19|20)\d{2})\b/#) {
            filters.releaseYear = Int(match.year)!
        }

        if let match = query.firstMatch(of: #/rat(?:ed|ing)\s+(?:above|over|at least)\s+(?<value>\d+(?:\.\d+)?)/#) {
            filters.minRating = Double(match.value)!
        } else if query.contains("highly rated") || query.contains("top rated") || query.contains("best") {
            filters.minRating = 7.0
            filters.sortBy = "vote_average.desc"
        }

        var genres = Set<Int>()
        for (name, id) in Self.genreIDs where query.contains(name) {
            genres.insert(id)
        }
        filters.genreIDs = genres.sorted()

        let hasFilters = !filters.genreIDs.isEmpty
            || filters.releaseYear != nil
            || filters.yearRange != nil
            || filters.minRating != nil

        return hasFilters ? .discover(filters) : .keyword(trimmed)
    }
}
