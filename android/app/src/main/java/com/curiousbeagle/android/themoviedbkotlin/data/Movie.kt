package com.curiousbeagle.android.themoviedbkotlin.data

import java.time.LocalDate
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class Movie(
    val id: Int,
    val title: String,
    @SerialName("poster_path") val posterPath: String? = null,
    @SerialName("backdrop_path") val backdropPath: String? = null,
    @SerialName("release_date")
    @Serializable(with = LenientLocalDateSerializer::class)
    val releaseDate: LocalDate? = null,
    val adult: Boolean = false,
    @SerialName("original_language") val originalLanguage: String,
    @SerialName("original_title") val originalTitle: String,
    val overview: String,
    val popularity: Double,
    val video: Boolean = false,
    @SerialName("vote_average") val voteAverage: Double,
    @SerialName("vote_count") val voteCount: Int,
) {
    val posterUrl: String? get() = TmdbImage.url(posterPath, TmdbImage.POSTER_SIZE)
    val backdropUrl: String? get() = TmdbImage.url(backdropPath, TmdbImage.BACKDROP_SIZE)

    companion object {
        /** A placeholder movie used by previews and tests. */
        val sample = Movie(
            id = 9999,
            title = "Sample Movie",
            posterPath = "/samplePoster.jpg",
            backdropPath = "/sampleBackdrop.jpg",
            releaseDate = LocalDate.of(2024, 6, 15),
            adult = false,
            originalLanguage = "en",
            originalTitle = "Sample Movie",
            overview = "A placeholder movie used by previews and tests.",
            popularity = 42.0,
            video = false,
            voteAverage = 7.5,
            voteCount = 1234,
        )
    }
}

@Serializable
data class MovieResponse(
    val page: Int,
    val results: List<Movie>,
    @SerialName("total_pages") val totalPages: Int,
    @SerialName("total_results") val totalResults: Int,
)
