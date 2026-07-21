package com.curiousbeagle.android.themoviedbkotlin

import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.MovieRepository
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.MovieResponse
import com.curiousbeagle.android.themoviedbkotlin.data.MultiSearchResponse
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbClient
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbException
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.BannerError
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.ErrorKind
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.LoadState
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.SearchState
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertInstanceOf
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Nested
import org.junit.jupiter.api.Tag
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.ValueSource

/**
 * Pinned edge cases and past defects. Each test documents the specific
 * failure it prevents from coming back.
 */
@Tag("regression")
class RegressionTest {

    @Nested
    @Tag("decoding")
    inner class Decoding {
        // TMDB sends "" (not null) for unknown release dates; a strict date
        // decoder would throw and drop the whole movie.
        @ParameterizedTest
        @ValueSource(strings = ["", "not-a-date"])
        fun `unparseable release dates decode as null, not as failures`(raw: String) {
            val movie = TmdbClient.json.decodeFromString<Movie>(TestFixtures.movieJson(raw))
            assertNull(movie.releaseDate)
        }

        // Sparse catalogue entries carry null image paths; the UI must get
        // null URLs rather than a decode failure or a broken URL.
        @Test
        fun `null image paths decode as null paths and null URLs`() {
            val movie = TmdbClient.json.decodeFromString<Movie>(TestFixtures.movieWithMissingOptionals)

            assertNull(movie.posterPath)
            assertNull(movie.backdropPath)
            assertNull(movie.posterUrl)
            assertNull(movie.backdropUrl)
        }

        // Real responses include keys the model doesn't declare (genre_ids);
        // decoding must ignore them. Also pins integer vote_average.
        @Test
        fun `unknown response keys are ignored and integer ratings decode`() {
            val movie = TmdbClient.json.decodeFromString<Movie>(TestFixtures.movieWithUnknownKeys)

            assertEquals("The Matrix Reloaded", movie.title)
            assertEquals(8.0, movie.voteAverage)
        }

        // /search/multi mixes in person entries (and may add new media types);
        // they must be skipped, never fail the whole response.
        @Test
        fun `person and unknown media types are skipped, not fatal`() {
            val mixed = TmdbClient.json.decodeFromString<MultiSearchResponse>(
                TestFixtures.multiSearchResponse
            )
            assertEquals(2, mixed.results.size)

            val peopleOnly = TmdbClient.json.decodeFromString<MultiSearchResponse>(
                TestFixtures.multiSearchOnlyPeople
            )
            assertTrue(peopleOnly.results.isEmpty())
        }

        // TV shows use first_air_date with the same empty-string convention
        // as movie release dates.
        @Test
        fun `a TV show with an empty first_air_date decodes with null date`() {
            val json = TestFixtures.tvShowResult.replace("2022-02-03", "")
            val show = TmdbClient.json.decodeFromString<TvShow>(json)
            assertNull(show.firstAirDate)
        }

        @Test
        fun `TV shows with null image paths decode with null URLs`() {
            val show = TmdbClient.json.decodeFromString<TvShow>(TestFixtures.tvShowMissingOptionals)

            assertNull(show.posterUrl)
            assertNull(show.backdropUrl)
            assertNull(show.firstAirDate)
        }

        // Sparsely catalogued titles have no credited director and an empty
        // cast; the details screen must render, not crash or fail decoding.
        @Test
        fun `details without a director decode with director == null`() {
            val details = TmdbClient.json.decodeFromString<com.curiousbeagle.android.themoviedbkotlin.data.MovieDetails>(
                TestFixtures.movieDetailsNoDirector
            )

            assertNull(details.director)
            assertTrue(details.topCast.isEmpty())
            assertNull(details.backdropUrl)
        }

        // TV counterpart: no creators, no season counts, empty cast.
        @Test
        fun `TV details without creators decode with creators == null`() {
            val details = TmdbClient.json.decodeFromString<com.curiousbeagle.android.themoviedbkotlin.data.TvShowDetails>(
                TestFixtures.tvShowDetailsNoCreators
            )

            assertNull(details.creators)
            assertNull(details.seasonsSummary)
            assertTrue(details.topCast.isEmpty())
            assertNull(details.backdropUrl)
        }
    }

    @Nested
    @Tag("networking")
    inner class Networking {
        private lateinit var server: MockWebServer

        @BeforeEach
        fun setUp() {
            server = MockWebServer()
            server.start()
        }

        @AfterEach
        fun tearDown() {
            server.shutdown()
        }

        private fun repository() =
            MovieRepository(TmdbClient.create(server.url("/3/").toString(), "abc123"))

        @ParameterizedTest
        @ValueSource(ints = [401, 404, 500])
        fun `non-2xx statuses surface as TmdbException Http`(status: Int) = runTest {
            server.enqueue(MockResponse().setResponseCode(status))

            val error = runCatching { repository().discoverMovies() }.exceptionOrNull()

            val http = assertInstanceOf(TmdbException.Http::class.java, error)
            assertEquals(status, http.statusCode)
        }

        @Test
        fun `malformed JSON surfaces as TmdbException Decoding`() = runTest {
            server.enqueue(MockResponse().setBody("not json"))

            val error = runCatching { repository().discoverMovies() }.exceptionOrNull()

            assertInstanceOf(TmdbException.Decoding::class.java, error)
        }

        // Query values with spaces must reach TMDB percent-encoded, not raw —
        // a raw space silently truncates the query server-side.
        @Test
        fun `search queries with spaces are percent-encoded in the URL`() = runTest {
            server.enqueue(MockResponse().setBody(TestFixtures.multiSearchResponse))

            repository().searchAll("Jack Reacher")

            assertEquals("/3/search/multi?query=Jack%20Reacher", server.takeRequest().path)
        }

        @Test
        fun `the repository maps fake-seam HTTP failures the same way`() = runTest {
            val repository = MovieRepository(FakeTmdbApi { throw httpException(503) })

            val error = runCatching { repository.discoverMovies() }.exceptionOrNull()

            val http = assertInstanceOf(TmdbException.Http::class.java, error)
            assertEquals(503, http.statusCode)
        }
    }

    @OptIn(ExperimentalCoroutinesApi::class)
    @Nested
    @Tag("viewModel")
    @ExtendWith(MainDispatcherExtension::class)
    inner class ViewModel {
        @Test
        fun `a failed initial load reaches Failed with a friendly category, movies untouched`() = runTest {
            val viewModel = makeViewModel { throw httpException(500) }

            viewModel.loadMovies()
            advanceUntilIdle()

            assertEquals(LoadState.Failed(ErrorKind.SERVER), viewModel.state.value)
            assertTrue(viewModel.movies.value.isEmpty())
        }

        // A failed refresh used to flip state to Failed on iOS, hiding an
        // already-loaded list behind the full-screen error view.
        @Test
        fun `a failed refresh keeps the loaded list and raises a retryable banner`() = runTest {
            var shouldFail = false
            val viewModel = makeViewModel { path ->
                if (shouldFail) throw httpException(500)
                TestFixtures.discoverResponse
            }

            viewModel.loadMovies()
            advanceUntilIdle()
            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertNull(viewModel.banner.value)

            shouldFail = true
            viewModel.loadMovies()
            advanceUntilIdle()

            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertEquals(2, viewModel.movies.value.size)
            assertEquals(
                BannerError(ErrorKind.SERVER, BannerError.Operation.Load),
                viewModel.banner.value,
            )
        }

        @Test
        fun `retrying from the banner re-runs the request and clears it`() = runTest {
            var shouldFail = true
            val viewModel = makeViewModel { path ->
                if (shouldFail) throw httpException(500)
                TestFixtures.discoverResponse
            }

            viewModel.loadMovies()
            advanceUntilIdle()
            assertEquals(LoadState.Failed(ErrorKind.SERVER), viewModel.state.value)
            assertNotNull(viewModel.banner.value)

            shouldFail = false
            viewModel.retryBanner()
            advanceUntilIdle()

            assertNull(viewModel.banner.value)
            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertEquals(2, viewModel.movies.value.size)
        }

        // Connectivity failures must read as "no network", not as a server
        // problem — and raw error text must never reach a state.
        @Test
        fun `connectivity failures classify as the offline category`() = runTest {
            val viewModel = makeViewModel { throw java.io.IOException("socket closed") }

            viewModel.loadMovies()
            advanceUntilIdle()

            assertEquals(LoadState.Failed(ErrorKind.OFFLINE), viewModel.state.value)
            assertEquals(ErrorKind.OFFLINE, viewModel.banner.value?.kind)
        }

        // Anything unrecognized buckets into GENERIC — the catch-all that
        // keeps under-the-hood errors off the screen.
        @Test
        fun `unknown errors classify as the generic category`() = runTest {
            val viewModel = makeViewModel { throw IllegalStateException("mystery") }

            viewModel.loadMovies()
            advanceUntilIdle()

            assertEquals(LoadState.Failed(ErrorKind.GENERIC), viewModel.state.value)
            assertEquals(ErrorKind.GENERIC, viewModel.banner.value?.kind)
        }

        @Test
        fun `a search with no matches reaches NoResults carrying the query`() = runTest {
            val viewModel = makeViewModel { path ->
                if (path == "search/multi") TestFixtures.emptySearchResponse
                else TestFixtures.discoverResponse
            }
            viewModel.onQueryChange("zzzz no such movie")

            viewModel.search()
            advanceUntilIdle()

            assertEquals(
                SearchState.NoResults(query = "zzzz no such movie"),
                viewModel.searchState.value,
            )
            assertTrue(viewModel.searchResults.value.isEmpty())
        }

        @Test
        fun `a failed search reaches Failed and leaves the popular list untouched`() = runTest {
            val viewModel = makeViewModel { path ->
                if (path == "search/multi") throw httpException(500)
                TestFixtures.discoverResponse
            }
            viewModel.loadMovies()
            advanceUntilIdle()
            viewModel.onQueryChange("Matrix")

            viewModel.search()
            advanceUntilIdle()

            assertEquals(SearchState.Failed(ErrorKind.SERVER), viewModel.searchState.value)
            assertEquals(
                BannerError(ErrorKind.SERVER, BannerError.Operation.Search("Matrix")),
                viewModel.banner.value,
            )
            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertEquals(2, viewModel.movies.value.size)
        }

        @Test
        fun `a failed details fetch returns Failed and leaves the list untouched`() = runTest {
            val viewModel = makeViewModel { path ->
                if (path.startsWith("movie/")) throw httpException(500)
                TestFixtures.discoverResponse
            }
            viewModel.loadMovies()
            advanceUntilIdle()

            val state = viewModel.fetchDetails(viewModel.movies.value.first())

            assertEquals(
                com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.DetailsLoadState.Failed(ErrorKind.SERVER),
                state,
            )
            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertEquals(2, viewModel.movies.value.size)
        }

        @Test
        fun `a failed TV details fetch returns Failed and leaves the list untouched`() = runTest {
            val viewModel = makeViewModel { path ->
                if (path.startsWith("tv/")) throw httpException(500)
                TestFixtures.discoverResponse
            }
            viewModel.loadMovies()
            advanceUntilIdle()

            val state = viewModel.fetchDetails(
                com.curiousbeagle.android.themoviedbkotlin.data.TvShow.sample
            )

            assertEquals(
                com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.TvDetailsLoadState.Failed(ErrorKind.SERVER),
                state,
            )
            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertEquals(2, viewModel.movies.value.size)
        }

        // The 2017 app saved movie.adult into the favorite field, so
        // favoriting never actually worked. Pin the round trip.
        @Test
        fun `toggling a favorite adds it, toggling again removes it`() = runTest {
            val viewModel = makeViewModel()
            viewModel.loadMovies()
            advanceUntilIdle()
            val movie = viewModel.movies.value[0]

            assertFalse(viewModel.isFavorite(movie))

            viewModel.toggleFavorite(movie)
            assertTrue(viewModel.isFavorite(movie))
            assertEquals(listOf<MediaItem>(MediaItem.MovieItem(movie)), viewModel.favoriteItems.value)

            viewModel.toggleFavorite(movie)
            assertFalse(viewModel.isFavorite(movie))
            assertTrue(viewModel.favoriteItems.value.isEmpty())
        }

        // TMDB movie and TV ids are separate catalogs that can collide —
        // Movie.sample and TvShow.sample deliberately share id 9999.
        @Test
        fun `favoriting a movie never favorites a TV show with the same id`() = runTest {
            val viewModel = makeViewModel()
            val movieItem = MediaItem.MovieItem(Movie.sample)
            val tvItem = MediaItem.TvItem(TvShow.sample)

            viewModel.toggleFavorite(movieItem)

            assertTrue(viewModel.isFavorite(movieItem))
            assertFalse(viewModel.isFavorite(tvItem))

            viewModel.toggleFavorite(tvItem)
            viewModel.toggleFavorite(movieItem)

            assertFalse(viewModel.isFavorite(movieItem))
            assertTrue(viewModel.isFavorite(tvItem))
        }

        @Test
        fun `favorites list orders newest first`() = runTest {
            val viewModel = makeViewModel()
            val movieItem = MediaItem.MovieItem(Movie.sample)
            val tvItem = MediaItem.TvItem(TvShow.sample)

            viewModel.toggleFavorite(movieItem)
            viewModel.toggleFavorite(tvItem)

            assertEquals(listOf(tvItem, movieItem), viewModel.favoriteItems.value)
        }

        // The reported iOS bug: a TV show favorited from search results
        // vanished from the Favorites tab because only loaded movies were
        // rendered. Snapshots must survive leaving search mode.
        @Test
        fun `a TV favorite stays in the favorites list after clearing search`() = runTest {
            val viewModel = makeViewModel()
            viewModel.onQueryChange("Jack Reacher")
            viewModel.search()
            advanceUntilIdle()
            val tvItem = viewModel.searchResults.value[1]
            assertEquals("TV", tvItem.mediaTypeLabel)

            viewModel.toggleFavorite(tvItem)
            viewModel.clearSearch()

            assertEquals(listOf(tvItem), viewModel.favoriteItems.value)
            assertTrue(viewModel.isFavorite(tvItem))
        }

        // Snapshots persist in wire format; optional fields and null dates
        // must survive the save → load round trip.
        @Test
        fun `favorite snapshots round-trip null image paths and dates`() = runTest {
            val sparse = TmdbClient.json.decodeFromString<Movie>(TestFixtures.movieWithMissingOptionals)
            val item = MediaItem.MovieItem(sparse)
            val store = makeFavoritesStore()

            store.save(listOf(item))

            assertEquals(listOf<MediaItem>(item), store.load())
        }

        @Test
        fun `favorites persist across view model instances`() = runTest {
            val store = makeFavoritesStore()

            val first = makeViewModel(favoritesStore = store)
            first.loadMovies()
            advanceUntilIdle()
            first.toggleFavorite(first.movies.value[0])
            advanceUntilIdle()

            val second = makeViewModel(favoritesStore = store)
            second.loadMovies()
            advanceUntilIdle()

            assertTrue(second.isFavorite(second.movies.value[0]))
            assertFalse(second.isFavorite(second.movies.value[1]))
        }

        // Requirement: with no network, the search button must be disabled
        // and a search attempt must be a no-op.
        @Test
        fun `going offline disables search, coming back online re-enables it`() = runTest {
            val viewModel = makeViewModel()
            viewModel.onQueryChange("Matrix")
            assertTrue(viewModel.canSearch)

            viewModel.updateConnectivity(isOnline = false)
            assertFalse(viewModel.canSearch)

            viewModel.search()
            advanceUntilIdle()
            assertEquals(SearchState.Idle, viewModel.searchState.value)

            viewModel.updateConnectivity(isOnline = true)
            assertTrue(viewModel.canSearch)
        }
    }
}
