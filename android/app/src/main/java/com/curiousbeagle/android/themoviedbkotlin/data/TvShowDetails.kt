package com.curiousbeagle.android.themoviedbkotlin.data

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * GET /tv/{id}?append_to_response=credits. TV shows credit creators
 * (created_by) rather than a director, and carry season/episode counts.
 */
@Serializable
data class TvShowDetails(
    val id: Int,
    val name: String,
    @SerialName("backdrop_path") val backdropPath: String? = null,
    @SerialName("number_of_seasons") val numberOfSeasons: Int? = null,
    @SerialName("number_of_episodes") val numberOfEpisodes: Int? = null,
    @SerialName("created_by") val createdBy: List<Creator> = emptyList(),
    val credits: Credits,
) {
    @Serializable
    data class Creator(val name: String)

    /** The show's creator(s), comma-joined; null when none is listed. */
    val creators: String?
        get() = createdBy.map(Creator::name)
            .takeIf { it.isNotEmpty() }
            ?.joinToString(", ")

    /** "3 seasons · 24 episodes" — omitting whichever counts are missing. */
    val seasonsSummary: String?
        get() {
            val parts = buildList {
                numberOfSeasons?.let { add(if (it == 1) "1 season" else "$it seasons") }
                numberOfEpisodes?.let { add(if (it == 1) "1 episode" else "$it episodes") }
            }
            return parts.takeIf { it.isNotEmpty() }?.joinToString(" · ")
        }

    /** Top-billed cast for the thumbnail rail. */
    val topCast: List<CastMember> get() = credits.cast.take(10)

    val backdropUrl: String? get() = TmdbImage.url(backdropPath, TmdbImage.BACKDROP_SIZE)

    companion object {
        /** Placeholder details matching TvShow.sample, for previews and tests. */
        val sample = TvShowDetails(
            id = 9999,
            name = "Sample Series",
            backdropPath = "/sampleSeriesBackdrop.jpg",
            numberOfSeasons = 3,
            numberOfEpisodes = 24,
            createdBy = listOf(Creator("Sample Creator")),
            credits = Credits(
                cast = listOf(
                    CastMember("sample-tv-cast-1", "Series Lead", "The Investigator", null),
                    CastMember("sample-tv-cast-2", "Series Support", "The Partner", null),
                ),
                crew = emptyList(),
            ),
        )
    }
}
