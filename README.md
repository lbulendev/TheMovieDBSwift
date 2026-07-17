# TheMovieDBSwift

A small iOS app that browses popular movies from [The Movie Database (TMDB)](https://www.themoviedb.org/) API. Originally written in 2017 with UIKit, storyboards, completion-handler networking, and Core Data; rewritten in 2026 as a modern SwiftUI app to demonstrate current iOS practices.

## Features

- Popular-movies list with posters, release dates, and ratings
- Title search against TMDB's `/search/multi` endpoint, returning movies **and** TV series in one ranked list (person results are skipped by a lossy decoder), with a no-results state and a search button that disables while the device is offline (`NWPathMonitor`)
- TV series detail screen with seasons/episodes counts, creators, and cast, from `/tv/{id}?append_to_response=credits`; favorites are namespaced (`movie-603` vs `tv-603`) because TMDB's movie and TV catalogs have colliding ids, with one-time migration of previously saved favorites
- Movie detail screen with backdrop art, stats, and overview, plus director and a cast thumbnail rail fetched on demand from `/movie/{id}?append_to_response=credits`
- Favorites, persisted locally and shown in their own tab
- Pull-to-refresh, loading/error states with retry; a failed refresh keeps the loaded list and shows a transient error banner instead of blanking the screen
- Dark mode and Dynamic Type support (semantic colors/fonts, `@ScaledMetric` artwork, dedicated previews)

## Architecture

- **SwiftUI + `@Observable`** — `@main` App entry, `NavigationStack`/`TabView`, `AsyncImage` for artwork; no storyboards, no UIKit view controllers
- **Swift 6** with strict concurrency; `async/await` throughout
- **Generic networking layer** — a protocol-based `NetworkService` with a `URLSession` implementation, a composable `Endpoint` type (path, query items, headers), and a thin typed `MovieClient` on top
- **Bearer-token auth** — TMDB v4 read access token sent as an `Authorization` header
- **MVVM** — `MovieListViewModel` (`@MainActor @Observable`) owns load state and favorites; views stay declarative
- **Dependency injection** — the network service and `UserDefaults` are injected, so every layer is testable without the network

```
TheMovieDBSwift/
├── App/            @main entry, preview support
├── Networking/     Endpoint, NetworkService, MovieClient, mock
├── Models/         Movie, MovieResponse (Decodable)
├── ViewModels/     MovieListViewModel
└── Views/          RootView, list, row, detail, favorites
```

## Requirements

- Xcode 16+, iOS 17.6+
- A TMDB v4 read access token (free at [themoviedb.org/settings/api](https://www.themoviedb.org/settings/api))

## Setup

The API credentials are injected at build time via a git-ignored xcconfig:

1. Copy `Secrets.xcconfig.template` to `Secrets.xcconfig`
2. Set `TMDBToken` to your TMDB v4 read access token — either paste it literally, or reference the `TMDB_TOKEN` environment variable with `TMDBToken = $(TMDB_TOKEN)` (the env-var form requires building via `xcodebuild` from a shell that exports it, or launching Xcode from that shell)
3. Build and run

The value flows `Secrets.xcconfig → Info.plist → Bundle.main` at runtime; the app fails fast at launch with a clear message if the token is missing.

## Tests

Unit tests use **Swift Testing** (`@Test`, `#expect`, tags, parameterized cases) and run with `⌘U`. Suites are organized by purpose, so test plans can run the right depth at the right time:

- **Smoke** (`.smoke`) — the critical path only: decode a response, build an authorized request, fetch through the service and client, land movies in the view model. If these fail, stop.
- **Sanity** (`.sanity`) — contract checks on helpers and the test data itself: header shapes, URL composition defaults, fixture integrity. Failures here usually mean the scaffolding drifted, not the product.
- **Regression** (`.regression`) — pinned edge cases and past defects with the reason documented on each test: empty/unparseable release dates, null image paths, unknown response keys, integer `vote_average`, non-Latin titles, HTTP error statuses, malformed JSON, and the favorites round trip (which was silently broken in the 2017 app).

Cross-cutting **area tags** (`.decoding`, `.networking`, `.viewModel`) let plans filter by component instead. Named test-case groups (`movie1`…`movie4`, each pinning a distinct decoding risk from a captured real TMDB response) feed parameterized tests, so each case passes or fails individually in the results. Network tests drive the real `URLSession` implementation through a per-host `URLProtocol` stub, and view-model tests each run on an isolated `UserDefaults` suite — everything executes in parallel with no shared state.
