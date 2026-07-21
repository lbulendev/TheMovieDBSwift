package com.curiousbeagle.android.themoviedbkotlin

import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.MovieRepository
import com.curiousbeagle.android.themoviedbkotlin.data.MovieResponse
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbClient
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.LoadState
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.SearchState
import java.time.LocalDate
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertInstanceOf
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Nested
import org.junit.jupiter.api.Tag
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith

/**
 * Critical path only: decode a response, build an authorized request, fetch
 * through the stack, land movies in the view model. If anything here fails,
 * stop and fix before reading other results.
 */
@Tag("smoke")
class   SmokeTest {

    @Nested
    @Tag("decoding")
    inner class Decoding {
        @Test
        fun `a typical movie decodes with all fields`() {
            val movie = TmdbClient.json.decodeFromString<Movie>(TestFixtures.fullMovie)

            assertEquals(603, movie.id)
            assertEquals("The Matrix", movie.title)
            assertEquals("/matrixPoster.jpg", movie.posterPath)
            assertEquals(LocalDate.of(1999, 3, 31), movie.releaseDate)
            assertEquals(25000, movie.voteCount)
        }

        @Test
        fun `a typical TV series decodes with all fields`() {
            val show = TmdbClient.json.decodeFromString<TvShow>(TestFixtures.tvShowResult)

            assertEquals(108978, show.id)
            assertEquals("Reacher", show.name)
            assertEquals("Reacher", show.originalName)
            assertEquals(LocalDate.of(2022, 2, 3), show.firstAirDate)
            assertEquals(8.1, show.voteAverage)
            assertEquals(1400, show.voteCount)
        }

        @Test
        fun `the discover envelope decodes`() {
            val response = TmdbClient.json.decodeFromString<MovieResponse>(TestFixtures.discoverResponse)

            assertEquals(1, response.page)
            assertEquals(500, response.totalPages)
            assertEquals(2, response.results.size)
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

        private fun repository(token: String = "abc123") =
            MovieRepository(TmdbClient.create(server.url("/3/").toString(), token))

        @Test
        fun `discover requests with auth and returns movies`() = runTest {
            server.enqueue(MockResponse().setBody(TestFixtures.discoverResponse))

            val movies = repository().discoverMovies()

            assertEquals(2, movies.size)
            assertEquals("The Matrix", movies.first().title)
            val request = server.takeRequest()
            assertEquals("/3/discover/movie?sort_by=popularity.desc", request.path)
            assertEquals("Bearer abc123", request.getHeader("Authorization"))
            assertEquals("application/json", request.getHeader("accept"))
        }

        @Test
        fun `movie details request appends credits`() = runTest {
            server.enqueue(MockResponse().setBody(TestFixtures.movieDetailsResponse))

            val details = repository().movieDetails(343611)

            assertEquals("/3/movie/343611?append_to_response=credits", server.takeRequest().path)
            assertEquals("Jack Reacher: Never Go Back", details.title)
            assertEquals("Edward Zwick", details.director)
            assertEquals(2, details.topCast.size)
        }

        @Test
        fun `tv details request appends credits`() = runTest {
            server.enqueue(MockResponse().setBody(TestFixtures.tvShowDetailsResponse))

            val details = repository().tvShowDetails(108978)

            assertEquals("/3/tv/108978?append_to_response=credits", server.takeRequest().path)
            assertEquals("Reacher", details.name)
            assertEquals(3, details.numberOfSeasons)
            assertEquals("Nick Santora", details.creators)
            assertEquals("Alan Ritchson", details.topCast.first().name)
        }

        @Test
        fun `multi-search returns movies and TV shows together`() = runTest {
            server.enqueue(MockResponse().setBody(TestFixtures.multiSearchResponse))

            val items = repository().searchAll("Jack Reacher")

            assertEquals(2, items.size)
            val movie = assertInstanceOf(MediaItem.MovieItem::class.java, items[0])
            val show = assertInstanceOf(MediaItem.TvItem::class.java, items[1])
            assertEquals("Jack Reacher: Never Go Back", movie.movie.title)
            assertEquals("Reacher", show.show.name)
            assertEquals("/3/search/multi?query=Jack%20Reacher", server.takeRequest().path)
        }
    }

    @OptIn(ExperimentalCoroutinesApi::class)
    @Nested
    @Tag("viewModel")
    @ExtendWith(MainDispatcherExtension::class)
    inner class ViewModel {
        @Test
        fun `loadMovies reaches Loaded with movies populated`() = runTest {
            val viewModel = makeViewModel()

            viewModel.loadMovies()
            advanceUntilIdle()

            assertEquals(LoadState.Loaded, viewModel.state.value)
            assertEquals(2, viewModel.movies.value.size)
            assertEquals("The Matrix", viewModel.movies.value.first().title)
        }

        @Test
        fun `search reaches Results with mixed movie and TV items`() = runTest {
            val viewModel = makeViewModel()
            viewModel.onQueryChange("Jack Reacher")

            viewModel.search()
            advanceUntilIdle()

            assertEquals(SearchState.Results, viewModel.searchState.value)
            assertEquals(2, viewModel.searchResults.value.size)
            assertEquals(
                listOf("Movie", "TV"),
                viewModel.searchResults.value.map(MediaItem::mediaTypeLabel),
            )
        }

        @Test
        fun `favoriting a movie and a TV show lists both, surviving relaunch`() = runTest {
            val store = makeFavoritesStore()
            val first = makeViewModel(favoritesStore = store)
            first.loadMovies()
            first.onQueryChange("Jack Reacher")
            first.search()
            advanceUntilIdle()

            first.toggleFavorite(first.movies.value[0])
            first.toggleFavorite(first.searchResults.value[1])
            advanceUntilIdle()

            assertEquals(2, first.favoriteItems.value.size)
            assertEquals(
                setOf("Movie", "TV"),
                first.favoriteItems.value.map(MediaItem::mediaTypeLabel).toSet(),
            )

            // A fresh view model on the same store decodes the snapshots —
            // the favorites tab renders both without any list being loaded.
            val second = makeViewModel(favoritesStore = store)
            advanceUntilIdle()
            assertEquals(first.favoriteItems.value, second.favoriteItems.value)
        }

        @Test
        fun `fetchDetails returns Loaded with director and cast`() = runTest {
            val viewModel = makeViewModel { path ->
                if (path.startsWith("movie/")) TestFixtures.movieDetailsResponse
                else TestFixtures.discoverResponse
            }

            val state = viewModel.fetchDetails(Movie.sample)

            val loaded = assertInstanceOf(
                com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.DetailsLoadState.Loaded::class.java,
                state,
            )
            assertEquals("Edward Zwick", loaded.details.director)
            assertEquals("Tom Cruise", loaded.details.topCast.first().name)
        }

        @Test
        fun `fetchDetails for a TV show returns Loaded with creators and cast`() = runTest {
            val viewModel = makeViewModel { path ->
                if (path.startsWith("tv/")) TestFixtures.tvShowDetailsResponse
                else TestFixtures.discoverResponse
            }

            val state = viewModel.fetchDetails(TvShow.sample)

            val loaded = assertInstanceOf(
                com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.TvDetailsLoadState.Loaded::class.java,
                state,
            )
            assertEquals("Nick Santora", loaded.details.creators)
            assertEquals(3, loaded.details.numberOfSeasons)
            assertEquals("Alan Ritchson", loaded.details.topCast.first().name)
        }
    }
}
