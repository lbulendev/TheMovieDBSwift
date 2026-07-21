package com.curiousbeagle.android.themoviedbkotlin

import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.MediaItemSerializer
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.MultiSearchResponse
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbClient
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.LoadState
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.SearchState
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Nested
import org.junit.jupiter.api.Tag
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith

/**
 * Contract checks on helpers, defaults, and the test data itself. A failure
 * here usually means the scaffolding drifted, not that the product broke.
 */
@Tag("sanity")
class SanityTest {

    @Nested
    @Tag("decoding")
    inner class TestDataIntegrity {
        @Test
        fun `every fixture decodes with the production Json configuration`() {
            assertEquals(
                2,
                TmdbClient.json.decodeFromString<com.curiousbeagle.android.themoviedbkotlin.data.MovieResponse>(
                    TestFixtures.discoverResponse
                ).results.size,
            )
            assertEquals(
                2,
                TmdbClient.json.decodeFromString<MultiSearchResponse>(
                    TestFixtures.multiSearchResponse
                ).results.size,
            )
        }

        @Test
        fun `the sample movie composes image URLs`() {
            assertEquals("https://image.tmdb.org/t/p/w500/samplePoster.jpg", Movie.sample.posterUrl)
            assertEquals("https://image.tmdb.org/t/p/w780/sampleBackdrop.jpg", Movie.sample.backdropUrl)
        }

        @Test
        fun `the sample TV show composes image URLs`() {
            assertEquals("https://image.tmdb.org/t/p/w500/sampleSeriesPoster.jpg", TvShow.sample.posterUrl)
            assertEquals("https://image.tmdb.org/t/p/w780/sampleSeriesBackdrop.jpg", TvShow.sample.backdropUrl)
        }
    }

    @Nested
    @Tag("decoding")
    inner class MediaItemAccessors {
        @Test
        fun `a movie item surfaces movie fields`() {
            val item = MediaItem.MovieItem(Movie.sample)

            assertEquals("movie-9999", item.id)
            assertEquals("Sample Movie", item.displayTitle)
            assertEquals("Movie", item.mediaTypeLabel)
            assertEquals(Movie.sample.releaseDate, item.displayDate)
            assertEquals(Movie.sample.posterUrl, item.posterUrl)
        }

        @Test
        fun `a TV item surfaces show fields`() {
            val item = MediaItem.TvItem(TvShow.sample)

            assertEquals("tv-9999", item.id)
            assertEquals("Sample Series", item.displayTitle)
            assertEquals("TV", item.mediaTypeLabel)
            assertEquals(TvShow.sample.firstAirDate, item.displayDate)
            assertEquals(TvShow.sample.posterUrl, item.posterUrl)
        }
    }

    @Nested
    @Tag("decoding")
    inner class DetailsHelpers {
        private fun movieDetails() =
            TmdbClient.json.decodeFromString<com.curiousbeagle.android.themoviedbkotlin.data.MovieDetails>(
                TestFixtures.movieDetailsResponse
            )

        private fun tvDetails() =
            TmdbClient.json.decodeFromString<com.curiousbeagle.android.themoviedbkotlin.data.TvShowDetails>(
                TestFixtures.tvShowDetailsResponse
            )

        @Test
        fun `director picks only Director crew members`() {
            assertEquals("Edward Zwick", movieDetails().director)
        }

        @Test
        fun `cast thumbnails compose w185 profile URLs, null paths stay null`() {
            val cast = movieDetails().topCast
            assertEquals("https://image.tmdb.org/t/p/w185/tomCruise.jpg", cast[0].profileUrl)
            assertEquals(null, cast[1].profileUrl)
        }

        @Test
        fun `details backdrop composes a w780 URL`() {
            assertEquals(
                "https://image.tmdb.org/t/p/w780/detailBackdrop.jpg",
                movieDetails().backdropUrl,
            )
        }

        @Test
        fun `creators joins created_by names`() {
            assertEquals("Nick Santora", tvDetails().creators)
        }

        @Test
        fun `seasonsSummary formats season and episode counts`() {
            assertEquals("3 seasons · 24 episodes", tvDetails().seasonsSummary)
        }
    }

    @Nested
    @Tag("decoding")
    inner class SnapshotCoding {
        @Test
        fun `a movie item round-trips through JSON unchanged`() {
            val item: MediaItem = MediaItem.MovieItem(Movie.sample)
            val encoded = TmdbClient.json.encodeToString(MediaItemSerializer, item)
            assertEquals(item, TmdbClient.json.decodeFromString(MediaItemSerializer, encoded))
        }

        @Test
        fun `a TV item round-trips through JSON unchanged`() {
            val item: MediaItem = MediaItem.TvItem(TvShow.sample)
            val encoded = TmdbClient.json.encodeToString(MediaItemSerializer, item)
            assertEquals(item, TmdbClient.json.decodeFromString(MediaItemSerializer, encoded))
        }
    }

    @OptIn(ExperimentalCoroutinesApi::class)
    @Nested
    @Tag("viewModel")
    @ExtendWith(MainDispatcherExtension::class)
    inner class ViewModelDefaults {
        @Test
        fun `a fresh view model starts idle and empty`() {
            val viewModel = makeViewModel()

            assertEquals(LoadState.Idle, viewModel.state.value)
            assertTrue(viewModel.movies.value.isEmpty())
            assertEquals(SearchState.Idle, viewModel.searchState.value)
            assertTrue(viewModel.searchResults.value.isEmpty())
            assertTrue(viewModel.favoriteItems.value.isEmpty())
            assertTrue(viewModel.isOnline.value)
        }

        @Test
        fun `canSearch requires a non-blank query`() {
            val viewModel = makeViewModel()

            assertFalse(viewModel.canSearch)
            viewModel.onQueryChange("   ")
            assertFalse(viewModel.canSearch)
            viewModel.onQueryChange("Jack Reacher")
            assertTrue(viewModel.canSearch)
        }

        @Test
        fun `search with a blank query is a no-op`() = runTest {
            val viewModel = makeViewModel()
            viewModel.onQueryChange("   ")

            viewModel.search()
            advanceUntilIdle()

            assertEquals(SearchState.Idle, viewModel.searchState.value)
            assertTrue(viewModel.searchResults.value.isEmpty())
        }

        @Test
        fun `clearSearch resets query, results, and state`() = runTest {
            val viewModel = makeViewModel()
            viewModel.onQueryChange("Matrix")
            viewModel.search()
            advanceUntilIdle()
            assertEquals(SearchState.Results, viewModel.searchState.value)

            viewModel.clearSearch()

            assertTrue(viewModel.searchQuery.value.isEmpty())
            assertTrue(viewModel.searchResults.value.isEmpty())
            assertEquals(SearchState.Idle, viewModel.searchState.value)
        }
    }
}
