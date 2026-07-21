//
//  SearchMediaIntent.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import AppIntents

/// The background search action for Shortcuts flows: runs without opening
/// the app and hands the results to the next action as MediaEntity values.
/// Use OpenSearchIntent when the results should appear in the app instead.
/// Both run the same MediaSearchService as the in-app search bar, so
/// natural-language queries work identically from every entry point.
struct SearchMediaIntent: AppIntent {
    static let title: LocalizedStringResource = "Find Movies & TV (Background)"
    static let description = IntentDescription(
        "Searches TMDB without opening the app and returns the results for use in a Shortcuts flow — try “90s action movies” or a title like “Jack Reacher”."
    )

    @Parameter(title: "Query", requestValueDialog: "What do you want to watch?")
    var query: String

    static var parameterSummary: some ParameterSummary {
        Summary("Search for \(\.$query)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[MediaEntity]> & ProvidesDialog {
        let service = MediaSearchService(client: try MovieClient.liveThrowing())
        let items = try await service.search(query: query)
        let entities = Array(items.prefix(10)).map(MediaEntity.init(item:))

        let dialog: IntentDialog = entities.isEmpty
            ? "No results found for “\(query)”."
            : "Found \(entities.count) results for “\(query)”."
        return .result(value: entities, dialog: dialog)
    }
}

struct TheMovieDBAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        // Voice users expect to see results, so the spoken phrases open the
        // app; the background intent stays available as a Shortcuts action.
        AppShortcut(
            intent: OpenSearchIntent(),
            phrases: [
                "Search \(.applicationName) for movies",
                "Search for movies in \(.applicationName)",
                "Search for movies on \(.applicationName)",
                "Find movies in \(.applicationName)",
                "Find movies on \(.applicationName)",
                "Search \(.applicationName)",
                "Open \(.applicationName) search",
            ],
            shortTitle: "Search Movies & TV",
            systemImageName: "magnifyingglass"
        )
    }
}
