package com.curiousbeagle.android.themoviedbkotlin

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.emptyPreferences
import com.curiousbeagle.android.themoviedbkotlin.data.FavoritesStore
import com.curiousbeagle.android.themoviedbkotlin.data.MovieDetails
import com.curiousbeagle.android.themoviedbkotlin.data.MovieRepository
import com.curiousbeagle.android.themoviedbkotlin.data.MovieResponse
import com.curiousbeagle.android.themoviedbkotlin.data.MultiSearchResponse
import com.curiousbeagle.android.themoviedbkotlin.data.TvShowDetails
import kotlinx.coroutines.flow.MutableStateFlow
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbApi
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbClient
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.ResponseBody.Companion.toResponseBody
import org.junit.jupiter.api.extension.AfterEachCallback
import org.junit.jupiter.api.extension.BeforeEachCallback
import org.junit.jupiter.api.extension.ExtensionContext
import retrofit2.HttpException
import retrofit2.Response

/**
 * A fake at the API seam: `respond` supplies raw JSON per request path (or
 * throws), so nothing touches the network — the port of MovieClient.test.
 */
class FakeTmdbApi(
    private val respond: (path: String) -> String,
) : TmdbApi {
    override suspend fun discoverMovies(sortBy: String): MovieResponse =
        TmdbClient.json.decodeFromString(respond("discover/movie"))

    override suspend fun searchMulti(query: String): MultiSearchResponse =
        TmdbClient.json.decodeFromString(respond("search/multi"))

    override suspend fun movieDetails(id: Int, appendToResponse: String): MovieDetails =
        TmdbClient.json.decodeFromString(respond("movie/$id"))

    override suspend fun tvShowDetails(id: Int, appendToResponse: String): TvShowDetails =
        TmdbClient.json.decodeFromString(respond("tv/$id"))
}

/**
 * A DataStore backed by a StateFlow — the analog of the iOS tests' isolated
 * per-test UserDefaults suites. Sharing one instance across two view models
 * simulates an app relaunch with the same on-disk state.
 */
class InMemoryPreferencesDataStore : DataStore<Preferences> {
    private val state = MutableStateFlow(emptyPreferences())
    override val data = state

    override suspend fun updateData(transform: suspend (t: Preferences) -> Preferences): Preferences {
        val updated = transform(state.value)
        state.value = updated
        return updated
    }
}

fun makeFavoritesStore(): FavoritesStore = FavoritesStore(InMemoryPreferencesDataStore())

/** Builds a view model on a fake API; defaults serve the standard fixtures. */
fun makeViewModel(
    bannerDurationMillis: Long = 3_000,
    favoritesStore: FavoritesStore = makeFavoritesStore(),
    respond: (path: String) -> String = { path ->
        if (path == "search/multi") TestFixtures.multiSearchResponse
        else TestFixtures.discoverResponse
    },
): MovieListViewModel =
    MovieListViewModel(
        repository = MovieRepository(FakeTmdbApi(respond)),
        favoritesStore = favoritesStore,
        bannerDurationMillis = bannerDurationMillis,
    )

/** A retrofit HttpException carrying the given status, as the live stack throws. */
fun httpException(statusCode: Int): HttpException =
    HttpException(
        Response.error<Any>(
            statusCode,
            "".toResponseBody("application/json".toMediaType()),
        )
    )

/**
 * Installs a StandardTestDispatcher as Dispatchers.Main for each test, so
 * viewModelScope work runs on the runTest scheduler and virtual time.
 */
class MainDispatcherExtension : BeforeEachCallback, AfterEachCallback {
    override fun beforeEach(context: ExtensionContext) {
        Dispatchers.setMain(StandardTestDispatcher())
    }

    override fun afterEach(context: ExtensionContext) {
        Dispatchers.resetMain()
    }
}
