package com.curiousbeagle.android.themoviedbkotlin.data

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * Cast and crew as returned by append_to_response=credits — shared by
 * movie and TV detail responses.
 */
@Serializable
data class Credits(
    val cast: List<CastMember> = emptyList(),
    val crew: List<CrewMember> = emptyList(),
)

@Serializable
data class CastMember(
    // credit_id is the unique key — an actor playing two roles appears
    // twice with the same person id, which would break lazy-list identity.
    @SerialName("credit_id") val creditId: String,
    val name: String,
    val character: String? = null,
    @SerialName("profile_path") val profilePath: String? = null,
) {
    val profileUrl: String? get() = TmdbImage.url(profilePath, "w185")
}

@Serializable
data class CrewMember(
    val name: String,
    val job: String,
)

/**
 * GET /movie/{id}?append_to_response=credits — full details plus cast and
 * crew in a single request.
 */
@Serializable
data class MovieDetails(
    val id: Int,
    val title: String,
    @SerialName("backdrop_path") val backdropPath: String? = null,
    val credits: Credits,
) {
    /** The credited director(s), comma-joined; null when none is listed. */
    val director: String?
        get() = credits.crew.filter { it.job == "Director" }
            .map(CrewMember::name)
            .takeIf { it.isNotEmpty() }
            ?.joinToString(", ")

    /** Top-billed cast for the thumbnail rail. */
    val topCast: List<CastMember> get() = credits.cast.take(10)

    val backdropUrl: String? get() = TmdbImage.url(backdropPath, TmdbImage.BACKDROP_SIZE)

    companion object {
        /** Placeholder details matching Movie.sample, for previews and tests. */
        val sample = MovieDetails(
            id = 9999,
            title = "Sample Movie",
            backdropPath = "/sampleBackdrop.jpg",
            credits = Credits(
                cast = listOf(
                    CastMember("sample-cast-1", "Sample Actor", "The Lead", null),
                    CastMember("sample-cast-2", "Another Actor", "The Friend", null),
                ),
                crew = listOf(CrewMember("Sample Director", "Director")),
            ),
        )
    }
}
