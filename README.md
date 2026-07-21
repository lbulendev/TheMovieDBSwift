# TheMovieDBSwift

A small app that browses and searches movies and TV series from [The Movie Database (TMDB)](https://www.themoviedb.org/) API. Originally written in 2017 with UIKit, storyboards, completion-handler networking, and Core Data; rewritten in 2026 as a modern SwiftUI app to demonstrate current iOS practices — and since extended with multi-catalog search, natural-language queries, and App Intents. The repo now hosts two apps:

- **`iOS/`** — the SwiftUI app (the original and most complete)
- **`android/`** — a Kotlin/Jetpack Compose port of the core features (lists, search, details, favorites), mirroring the iOS architecture and test strategy

## Features

- **Popular movies** — poster list with ratings and release dates, pull-to-refresh; a failed refresh keeps the loaded list and shows a transient error banner instead of blanking the screen
- **Search across movies and TV** — one ranked list from `/search/multi`, with Movie/TV badges, a no-results state, and a search button that disables while the device is offline (`NWPathMonitor`). Person results are skipped by a lossy decoder that tolerates unknown media types
- **Natural-language queries** — "highly rated 90s sci-fi movies" parses into structured `/discover/movie` filters (genres, decade, rating floor with a vote-count guard) via a deterministic `QueryParser`; titles still search as text. Rules are deliberately conservative so "Blade Runner 2049" and "Last Action Hero" aren't misread as filters
- **Siri, Shortcuts & Spotlight** — two App Intents share the in-app search service: `Search & Show Results` opens the app with the results on screen (this one carries the Siri phrases — "Search TheMovieDBSwift for movies"), while `Find Movies & TV (Background)` runs without opening the app and returns `MediaEntity` values (title, type, year, rating) for use in Shortcuts flows
- **Movie details** — backdrop, stats, overview, director, and a cast thumbnail rail from `/movie/{id}?append_to_response=credits`
- **TV series details** — seasons/episodes counts, creators, and cast from `/tv/{id}?append_to_response=credits`
- **Favorites** — movies and shows together in their own tab, persisted as full JSON snapshots (in TMDB wire format, so one coding path serves network and storage) — the tab renders offline and independently of what's currently loaded. Ids are namespaced (`movie-603` vs `tv-603`) because TMDB's catalogs have colliding ids; both earlier id-only favorite formats migrate automatically, keeping hearts immediately and hydrating into snapshots as items reappear
- **Polish** — animated launch (app icon glides off the static launch screen, honoring Reduce Motion), dark mode, and Dynamic Type (`@ScaledMetric` artwork, semantic colors/fonts, dedicated previews)

## Architecture

- **SwiftUI + `@Observable`** — `@main` App entry, `NavigationStack`/`TabView`, `AsyncImage` for artwork; no storyboards, no UIKit view controllers
- **Swift 6** with strict concurrency; `async/await` throughout
- **Generic networking** — a protocol-based `NetworkService` with a `URLSession` implementation, a composable `Endpoint` type (path, query items, headers), and a thin typed `MovieClient` on top (bearer-token auth via TMDB v4 read access token)
- **Tagged-union media model** — `MediaItem` decodes `/search/multi` by discriminating on `media_type`, with a lossy array decoder for entries the app doesn't model
- **Search as a service** — `QueryParser` produces a `SearchPlan` (`.keyword` vs `.discover(filters)`); `MediaSearchService` executes it. The parser is deterministic and fully unit-tested, and the `SearchPlan` seam is where an on-device LLM parser (Foundation Models, iOS 26+) can drop in later
- **App Intents as thin shells** — the intent delegates to the same service the UI uses; all logic stays in tested types, and the client's throwing `liveThrowing()` factory means a missing token fails a Siri request gracefully instead of crashing
- **MVVM + dependency injection** — `MovieListViewModel` (`@MainActor @Observable`) owns load/search state and favorites; the network service and `UserDefaults` are injected, so every layer tests without the network

```
TheMovieDBSwift/
├── App/            @main entry, animated splash handoff, preview support
├── Intents/        SearchMediaIntent, MediaEntity, App Shortcuts
├── Networking/     Endpoint, NetworkService, MovieClient, NetworkMonitor, mock
├── Search/         QueryParser, SearchPlan, MediaSearchService
├── Models/         Movie, TVShow, MediaItem, MovieDetails, TVShowDetails
├── ViewModels/     MovieListViewModel
└── Views/          Root, list/search, rows, movie & TV detail, favorites
```

## Requirements

**Both platforms**
- A TMDB v4 read access token (free at [themoviedb.org/settings/api](https://www.themoviedb.org/settings/api))

**iOS (`iOS/`) — Xcode / Swift**
- Xcode 16+ (Swift 6)
- iOS 17.6+ deployment target

**Android (`android/`) — Android Studio / Kotlin**
- Android Studio (current stable; the project uses AGP 9.3, Kotlin 2.2, Gradle 9.5 via the wrapper)
- JDK 21 (the Studio-bundled JetBrains Runtime works — select it as the Gradle JDK)
- Android SDK platform 36 (minSdk 26 / target 36)

## Setup (iOS)

The API credentials are injected at build time via a git-ignored xcconfig:

1. Copy `Secrets.xcconfig.template` to `Secrets.xcconfig`
2. Set `TMDBToken` to your TMDB v4 read access token — either paste it literally, or reference the `TMDB_TOKEN` environment variable with `TMDBToken = $(TMDB_TOKEN)` (the env-var form requires building via `xcodebuild` from a shell that exports it, or launching Xcode from that shell)
3. Build and run with the shared `TheMovieDBSwift` scheme

The value flows `Secrets.xcconfig → Info.plist → Bundle.main` at runtime; the app fails fast at launch with a clear message if the token is missing (App Intents surface the same condition as a thrown error instead).

After one normal launch registers the App Shortcuts, try "Search TheMovieDBSwift for movies" with Siri, or run the `Search Movies & TV` action from the Shortcuts app.

## Tests

Unit tests use **Swift Testing** (`@Test`, `#expect`, tags, parameterized cases). Suites are organized by purpose, so test plans can run the right depth at the right time:

- **Smoke** (`.smoke`) — the critical path only: decode movie/TV/mixed responses, build authorized requests, route queries through the search service, land results in the view model. If these fail, stop.
- **Sanity** (`.sanity`) — contract checks on helpers and the test data itself: header shapes, URL composition, parser basics, App Intent entity mapping, fixture integrity. Failures here usually mean the scaffolding drifted, not the product.
- **Regression** (`.regression`) — pinned edge cases and past defects with the reason documented on each test: empty/unparseable dates, null image paths, unknown response keys, integer `vote_average`, non-Latin titles, person-entry skipping, movie/TV id collisions, the favorites migration, HTTP error statuses, malformed JSON, natural-language false positives (bare years, genre words inside titles, decade-century inference), and the favorites round trip (which was silently broken in the 2017 app).

Two committed test plans make the strategy executable: **FullTests** (default — every suite plus the UI launch test, with code coverage) and **SmokeTests** (the `.smoke` tag plus the launch test, for quick PR gates — pick it from the scheme's test-plan menu or pass `-testPlan SmokeTests` to `xcodebuild`). A UI launch smoke test (`XCUIApplication`, XCTest) covers the one tier unit tests can't: the app actually starting to a working tab bar.

Cross-cutting **area tags** (`.decoding`, `.networking`, `.viewModel`) let plans filter by component instead. Named test-case groups (`movie1`…`movie4`, each pinning a distinct decoding risk from a captured real TMDB response) feed parameterized tests, so each case passes or fails individually. Network tests drive the real `URLSession` implementation through a per-host `URLProtocol` stub, and view-model tests each run on an isolated `UserDefaults` suite — everything executes in parallel with no shared state.

## Android port (`android/`)

A Kotlin port of the core experience, written the way the iOS app is written — same defensive decoding rules, same state machines, same test taxonomy. App Intents and the natural-language parser are iOS-only for now; search goes straight to `/search/multi`.

**Stack** — Jetpack Compose + Material 3, `ViewModel` + `StateFlow` (the `@Observable` analog), Retrofit + OkHttp + kotlinx.serialization, Coil for artwork, type-safe Navigation Compose, and **Jetpack DataStore** for favorites. minSdk 26 / targetSdk 36, Kotlin DSL build with a version catalog.

**Feature parity** — popular movies list (a failed refresh keeps the list and shows a transient banner), mixed movie/TV search with the same lossy `media_type` decoder, offline-aware search gating (`ConnectivityManager` in place of `NWPathMonitor`), movie and TV detail screens with credits, and a Favorites tab.

**Favorites storage** — the iOS app persists favorites as JSON snapshots in TMDB wire format via `UserDefaults`; the Android port does exactly the same via Preferences DataStore (same `favoriteItemsV2` key, same tagged wire shape, same namespaced `movie-603` / `tv-603` ids), so one serializer serves network, storage, and tests on both platforms.

**Tests** — JUnit 5 with the same purpose tags (`smoke` / `sanity` / `regression`) and area tags as the Swift Testing suites, ported fixture-for-fixture: lenient dates, null image paths, integer `vote_average`, person-entry skipping, id-collision safety, the favorites round trip, HTTP error mapping through MockWebServer, and percent-encoded queries. The committed plans live in `android/TestPlans.md`:

```sh
./gradlew :app:testDebugUnitTest                      # FullTests
./gradlew :app:testDebugUnitTest -PincludeTags=smoke  # SmokeTests
```

**Setup (Android)** — open `android/` in Android Studio and add `TMDB_TOKEN=<v4 read access token>` to `android/local.properties` (git-ignored), the Gradle analog of `Secrets.xcconfig`; the app fails fast at launch if it's missing. The launcher icon is generated from the iOS app icon (`MovieDB-1024.png`) as adaptive-icon layers plus legacy mipmaps, so both apps share one mark.

## Future work

- **SwiftData (iOS)** — replace the `UserDefaults` favorites snapshots with a SwiftData model, and add an offline catalog cache (popular list and past search results browsable without a network)
- **Room (Android)** — the matching move on Android: promote favorites from DataStore to Room and cache the catalog for offline browsing, keeping the two apps' storage architectures in step
- **Natural-language search + assistant integration on Android** — port `QueryParser` behind the same search-plan seam, with App Shortcuts/AppFunctions as the App Intents analog
