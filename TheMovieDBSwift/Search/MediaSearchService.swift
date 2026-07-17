//
//  MediaSearchService.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import Foundation

/// Executes a user query end-to-end: parse into a SearchPlan, then route to
/// keyword search or filtered discovery. Shared by the in-app search bar and
/// the App Intent, so Siri/Shortcuts get the same natural-language handling.
struct MediaSearchService: Sendable {
    private let client: MovieClient
    private let parser = QueryParser()

    init(client: MovieClient) {
        self.client = client
    }

    func plan(for query: String) -> SearchPlan {
        parser.parse(query)
    }

    func search(query: String) async throws -> [MediaItem] {
        switch parser.parse(query) {
        case .keyword(let text):
            return try await client.searchAll(query: text)
        case .discover(let filters):
            return try await client.discoverMovies(filters: filters).map { .movie($0) }
        }
    }
}
