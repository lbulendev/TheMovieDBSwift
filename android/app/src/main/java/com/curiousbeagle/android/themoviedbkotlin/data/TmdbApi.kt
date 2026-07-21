package com.curiousbeagle.android.themoviedbkotlin.data

import kotlinx.serialization.json.Json
import okhttp3.Interceptor
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Response
import retrofit2.Retrofit
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import retrofit2.create
import retrofit2.http.GET
import retrofit2.http.Path
import retrofit2.http.Query

/** Typed surface of the TMDB endpoints the list features use. */
interface TmdbApi {
    /** GET /discover/movie — the popular list. */
    @GET("discover/movie")
    suspend fun discoverMovies(
        @Query("sort_by") sortBy: String = "popularity.desc",
    ): MovieResponse

    /**
     * GET /search/multi?query=… — movies and TV series in one ranked list.
     * Person results are skipped during decoding.
     */
    @GET("search/multi")
    suspend fun searchMulti(@Query("query") query: String): MultiSearchResponse

    /**
     * GET /movie/{id}?append_to_response=credits — details plus cast and
     * crew in one request instead of a second /credits round trip.
     */
    @GET("movie/{id}")
    suspend fun movieDetails(
        @Path("id") id: Int,
        @Query("append_to_response") appendToResponse: String = "credits",
    ): MovieDetails

    /** GET /tv/{id}?append_to_response=credits — series details plus cast and crew. */
    @GET("tv/{id}")
    suspend fun tvShowDetails(
        @Path("id") id: Int,
        @Query("append_to_response") appendToResponse: String = "credits",
    ): TvShowDetails
}

/** Adds the TMDB v4 bearer token and accept header to every request. */
internal class TmdbAuthInterceptor(private val bearerToken: String) : Interceptor {
    override fun intercept(chain: Interceptor.Chain): Response =
        chain.proceed(
            chain.request().newBuilder()
                .header("Authorization", "Bearer $bearerToken")
                .header("accept", "application/json")
                .build()
        )
}

object TmdbClient {
    const val BASE_URL = "https://api.themoviedb.org/3/"

    // Real responses include keys the models don't declare (genre_ids, …);
    // decoding must ignore them.
    val json = Json { ignoreUnknownKeys = true }

    fun create(baseUrl: String = BASE_URL, bearerToken: String): TmdbApi =
        Retrofit.Builder()
            .baseUrl(baseUrl)
            .client(
                OkHttpClient.Builder()
                    .addInterceptor(TmdbAuthInterceptor(bearerToken))
                    .build()
            )
            .addConverterFactory(json.asConverterFactory("application/json".toMediaType()))
            .build()
            .create()
}
