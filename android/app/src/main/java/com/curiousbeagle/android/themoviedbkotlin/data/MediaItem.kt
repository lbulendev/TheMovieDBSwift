package com.curiousbeagle.android.themoviedbkotlin.data

import java.time.LocalDate
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.descriptors.buildClassSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonEncoder
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * One result from /search/multi, discriminated by TMDB's media_type tag.
 * Movie and TV ids live in separate catalogs and can collide (movie 603 and
 * tv 603 are different titles), so identity is namespaced by type.
 */
@Serializable(with = MediaItemSerializer::class)
sealed interface MediaItem {
    data class MovieItem(val movie: Movie) : MediaItem
    data class TvItem(val show: TvShow) : MediaItem

    val id: String
        get() = when (this) {
            is MovieItem -> movieKey(movie.id)
            is TvItem -> tvKey(show.id)
        }

    val displayTitle: String
        get() = when (this) {
            is MovieItem -> movie.title
            is TvItem -> show.name
        }

    /** Release date for movies, first air date for series. */
    val displayDate: LocalDate?
        get() = when (this) {
            is MovieItem -> movie.releaseDate
            is TvItem -> show.firstAirDate
        }

    val posterUrl: String?
        get() = when (this) {
            is MovieItem -> movie.posterUrl
            is TvItem -> show.posterUrl
        }

    val voteAverage: Double
        get() = when (this) {
            is MovieItem -> movie.voteAverage
            is TvItem -> show.voteAverage
        }

    val mediaTypeLabel: String
        get() = when (this) {
            is MovieItem -> "Movie"
            is TvItem -> "TV"
        }

    companion object {
        fun movieKey(id: Int): String = "movie-$id"
        fun tvKey(id: Int): String = "tv-$id"
    }
}

object MediaItemSerializer : KSerializer<MediaItem> {
    override val descriptor: SerialDescriptor = buildClassSerialDescriptor("MediaItem")

    override fun deserialize(decoder: Decoder): MediaItem {
        val input = decoder as JsonDecoder
        val obj = input.decodeJsonElement().jsonObject
        return when (val type = obj["media_type"]?.jsonPrimitive?.contentOrNull) {
            "movie" -> MediaItem.MovieItem(input.json.decodeFromJsonElement(Movie.serializer(), obj))
            "tv" -> MediaItem.TvItem(input.json.decodeFromJsonElement(TvShow.serializer(), obj))
            else -> throw SerializationException("Unsupported media_type: $type")
        }
    }

    // Snapshots encode as the same tagged wire shape deserialize() reads, so
    // one coding path serves both the network and any local storage.
    override fun serialize(encoder: Encoder, value: MediaItem) {
        val output = encoder as JsonEncoder
        val (type, element) = when (value) {
            is MediaItem.MovieItem -> "movie" to output.json.encodeToJsonElement(Movie.serializer(), value.movie)
            is MediaItem.TvItem -> "tv" to output.json.encodeToJsonElement(TvShow.serializer(), value.show)
        }
        output.encodeJsonElement(
            JsonObject(element.jsonObject + ("media_type" to JsonPrimitive(type)))
        )
    }
}

/**
 * /search/multi envelope. Decodes leniently: entries that aren't movies or
 * TV shows (people, future media types) are skipped instead of failing the
 * whole response.
 */
@Serializable(with = MultiSearchResponseSerializer::class)
data class MultiSearchResponse(val results: List<MediaItem>)

object MultiSearchResponseSerializer : KSerializer<MultiSearchResponse> {
    override val descriptor: SerialDescriptor = buildClassSerialDescriptor("MultiSearchResponse")

    override fun deserialize(decoder: Decoder): MultiSearchResponse {
        val input = decoder as JsonDecoder
        val obj = input.decodeJsonElement().jsonObject
        val items = (obj["results"]?.jsonArray ?: emptyList()).mapNotNull { element ->
            try {
                input.json.decodeFromJsonElement(MediaItemSerializer, element)
            } catch (_: SerializationException) {
                null
            } catch (_: IllegalArgumentException) {
                null
            }
        }
        return MultiSearchResponse(items)
    }

    override fun serialize(encoder: Encoder, value: MultiSearchResponse) {
        throw UnsupportedOperationException("MultiSearchResponse is decode-only")
    }
}
