# TheMovieDBSwift

TMDB browser, two apps sharing one design: `iOS/` (SwiftUI, the original and
most complete — NL search + App Intents are iOS-only) and `android/`
(Compose port of lists/search/details/favorites). Global mobile conventions
in ~/.claude/CLAUDE.md apply; specifics below.

## Build & test

iOS (Xcode 27 beta is the active toolchain; prefer the iOS 26.5 sim —
the 27.0 sim wedges on diagnostics collection):

```sh
cd iOS && xcodebuild test -project TheMovieDBSwift.xcodeproj \
  -scheme TheMovieDBSwift -destination "id=6C8E1CF5-5CBE-45B4-9453-0E5588BD274F"
```

Android (no system Java — use the Studio JBR):

```sh
cd android && JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" \
  ./gradlew :app:testDebugUnitTest          # FullTests
  # -PincludeTags=smoke                     # SmokeTests plan (TestPlans.md)
```

Known toolchain bug: Xcode 27 beta's xcodebuild cannot read xctestplans
containing `selectedTags` ("plan could not be read"). Keep the tag-based
plans (correct for GUI/stable Xcode); filter on the CLI with
`-only-testing:<Target>/<SuiteName>` instead.

## Project notes

- iOS pbxproj is legacy format (hand-edited UIDs, NOT synchronized groups) —
  new files must be added to the pbxproj explicitly.
- Secrets: NO publicly available API keys, ever (iOS and Android). The
  TMDB token enters as an environment variable (`TMDB_TOKEN`):
  `iOS/Secrets.xcconfig` (`TMDBToken = $(TMDB_TOKEN)`, or a pasted literal
  locally — needed for Dock-launched Xcode) → Info.plist → Bundle, and
  `android/local.properties` `TMDB_TOKEN=` with a `System.getenv` fallback
  → BuildConfig. Both files git-ignored; never hardcode a key in source —
  public git history is forever, and a leaked key must be revoked at the
  provider.
- The `MediaItem` id namespace (`movie-603` / `tv-603`) exists because TMDB's
  movie and TV catalogs have colliding numeric ids — never key by bare id.
- Decoding is deliberately lenient: empty-string dates → nil, unknown
  `media_type` entries skipped, unknown keys ignored. Tests pin all of it.
- Favorites persist as JSON snapshots in TMDB wire format (UserDefaults on
  iOS, Preferences DataStore on Android, same `favoriteItemsV2` key) so one
  serializer serves network + storage on each platform.
- Error categories: offline / server / generic (see global conventions).
- The Android launcher icon is generated from
  `iOS/.../AppIcon.appiconset/MovieDB-1024.png` — regenerate the Android set
  when the iOS icon changes (script pattern: resize mipmaps + 61%-scaled
  adaptive foreground on `#FFFFFF`).
- Future work (README): SwiftData (iOS) + Room (Android) for offline catalog
  cache; NL search port to Android behind the SearchPlan seam.
