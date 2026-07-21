package com.curiousbeagle.android.themoviedbkotlin.data

import java.io.IOException
import kotlinx.serialization.SerializationException
import retrofit2.HttpException

/**
 * Thin, typed wrapper over the TMDB API: routes calls through TmdbApi and
 * maps transport failures onto TmdbException so the view model handles one
 * error vocabulary.
 */
class MovieRepository(private val api: TmdbApi) {

    suspend fun discoverMovies(): List<Movie> =
        tmdbCall { api.discoverMovies().results }

    suspend fun searchAll(query: String): List<MediaItem> =
        tmdbCall { api.searchMulti(query).results }

    suspend fun movieDetails(id: Int): MovieDetails =
        tmdbCall { api.movieDetails(id) }

    suspend fun tvShowDetails(id: Int): TvShowDetails =
        tmdbCall { api.tvShowDetails(id) }

    private inline fun <T> tmdbCall(block: () -> T): T =
        try {
            block()
        } catch (e: HttpException) {
            throw TmdbException.Http(e.code())
        } catch (e: SerializationException) {
            throw TmdbException.Decoding(e)
        } catch (e: IOException) {
            throw TmdbException.Network(e)
        }
}
