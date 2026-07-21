package com.curiousbeagle.android.themoviedbkotlin.data

import java.time.LocalDate
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * A TV series as returned by /search/tv and /search/multi. TMDB uses
 * different field names than movies: name/first_air_date instead of
 * title/release_date.
 */
@Serializable
data class TvShow(
    val id: Int,
    val name: String,
    @SerialName("poster_path") val posterPath: String? = null,
    @SerialName("backdrop_path") val backdropPath: String? = null,
    @SerialName("first_air_date")
    @Serializable(with = LenientLocalDateSerializer::class)
    val firstAirDate: LocalDate? = null,
    @SerialName("original_language") val originalLanguage: String,
    @SerialName("original_name") val originalName: String,
    val overview: String,
    val popularity: Double,
    @SerialName("vote_average") val voteAverage: Double,
    @SerialName("vote_count") val voteCount: Int,
) {
    val posterUrl: String? get() = TmdbImage.url(posterPath, TmdbImage.POSTER_SIZE)
    val backdropUrl: String? get() = TmdbImage.url(backdropPath, TmdbImage.BACKDROP_SIZE)

    companion object {
        /**
         * Deliberately shares Movie.sample's numeric id (9999) so tests can
         * prove movie and TV identities never collide.
         */
        val sample = TvShow(
            id = 9999,
            name = "Sample Series",
            posterPath = "/sampleSeriesPoster.jpg",
            backdropPath = "/sampleSeriesBackdrop.jpg",
            firstAirDate = LocalDate.of(2022, 2, 3),
            originalLanguage = "en",
            originalName = "Sample Series",
            overview = "A placeholder series used by previews and tests.",
            popularity = 12.0,
            voteAverage = 8.1,
            voteCount = 456,
        )
    }
}
