//
//  OpenSearchIntent.swift
//  TheMovieDBSwift
//
//  Created by Larry Bulen on 7/15/26.
//  Copyright © 2017-2026 Larry Bulen. All rights reserved.
//

import AppIntents

/// The foreground counterpart to SearchMediaIntent: opens the app and shows
/// the search results on screen. Drives the same MovieListViewModel the UI
/// uses (registered with AppDependencyManager at app launch), so the app
/// opens already in the .results state.
struct OpenSearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Search & Show Results"
    static let description = IntentDescription(
        "Opens the app with search results for your query — movies, TV shows, or natural language like “90s action movies”."
    )
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Query", requestValueDialog: "What do you want to watch?")
    var query: String

    static var parameterSummary: some ParameterSummary {
        Summary("Search the app for \(\.$query)")
    }

    @Dependency
    private var viewModel: MovieListViewModel

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        viewModel.searchQuery = query
        await viewModel.search()

        let dialog: IntentDialog
        switch viewModel.searchState {
        case .results:
            dialog = "Showing \(viewModel.searchResults.count) results for “\(query)”."
        case .noResults:
            dialog = "No results found for “\(query)”."
        case .failed(let message):
            dialog = "Search failed: \(message)"
        case .idle, .searching:
            dialog = "Searching for “\(query)”."
        }
        return .result(dialog: dialog)
    }
}
