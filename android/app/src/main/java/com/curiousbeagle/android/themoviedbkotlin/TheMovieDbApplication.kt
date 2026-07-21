package com.curiousbeagle.android.themoviedbkotlin

import android.app.Application
import android.content.Context
import androidx.datastore.preferences.preferencesDataStore
import com.curiousbeagle.android.themoviedbkotlin.data.FavoritesStore
import com.curiousbeagle.android.themoviedbkotlin.data.MovieRepository
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbClient

private val Context.favoritesDataStore by preferencesDataStore(name = "favorites")

class TheMovieDbApplication : Application() {

    /** App-scoped dependencies; small enough that manual wiring beats a DI framework. */
    lateinit var movieRepository: MovieRepository
        private set

    lateinit var favoritesStore: FavoritesStore
        private set

    override fun onCreate() {
        super.onCreate()
        // A missing token is a build misconfiguration; failing fast at launch
        // mirrors the iOS MovieClient.live() behavior.
        check(BuildConfig.TMDB_TOKEN.isNotBlank()) {
            "TMDB_TOKEN missing — add TMDB_TOKEN=<v4 read access token> to android/local.properties"
        }
        movieRepository = MovieRepository(TmdbClient.create(bearerToken = BuildConfig.TMDB_TOKEN))
        favoritesStore = FavoritesStore(favoritesDataStore)
    }
}
