# Test Plans

The Android port mirrors the iOS test taxonomy (`iOS/TestPlans/*.xctestplan`).
Every unit test carries one **purpose** tag (via its suite class) and one
**area** tag (via its nested class), so runs can filter either way.

## Tags

| Purpose tag  | Meaning                                                                 |
|--------------|-------------------------------------------------------------------------|
| `smoke`      | Critical-path checks. If any fail, the build is not worth testing further. Fast, no edge cases. |
| `sanity`     | Contract checks on helpers and test data. Failures usually mean a test-infrastructure problem, not a product bug. |
| `regression` | Pinned edge cases and past defects that must never come back (lenient dates, integer `vote_average`, skipped person entries…). |

Area tags: `decoding`, `networking`, `viewModel`. Favorites persistence
(DataStore) is covered under `viewModel` (toggle/persist behavior) and the
store round-trip tests in the regression suite.

## Plans

### FullTests (the pre-merge plan — everything)

```sh
./gradlew :app:testDebugUnitTest
```

### SmokeTests (the every-build plan — critical path only)

```sh
./gradlew :app:testDebugUnitTest -PincludeTags=smoke
```

`includeTags` accepts a comma-separated list, and area tags work too:

```sh
./gradlew :app:testDebugUnitTest -PincludeTags=smoke,regression
./gradlew :app:testDebugUnitTest -PincludeTags=decoding
```

## Instrumented tests

Compose UI tests live in `app/src/androidTest` and need a connected device
or emulator:

```sh
./gradlew :app:connectedDebugAndroidTest
```

They are the Android counterpart of the iOS UI-test target, which the iOS
plans include alongside the unit suites.
