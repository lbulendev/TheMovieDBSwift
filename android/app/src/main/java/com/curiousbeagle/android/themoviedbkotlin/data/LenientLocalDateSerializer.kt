package com.curiousbeagle.android.themoviedbkotlin.data

import java.time.LocalDate
import java.time.format.DateTimeParseException
import kotlinx.serialization.KSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.descriptors.nullable
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonEncoder
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * TMDB sends "" (not null) for unknown release dates, which would sink a
 * strict LocalDate decoder — so dates decode leniently: null, "", or any
 * unparseable string become null instead of failing the whole payload.
 */
object LenientLocalDateSerializer : KSerializer<LocalDate?> {
    @Suppress("EXPERIMENTAL_API_USAGE")
    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("LenientLocalDate", PrimitiveKind.STRING).nullable

    override fun deserialize(decoder: Decoder): LocalDate? {
        val element = (decoder as JsonDecoder).decodeJsonElement()
        val raw = (element as? JsonPrimitive)?.contentOrNull ?: return null
        return try {
            LocalDate.parse(raw)
        } catch (_: DateTimeParseException) {
            null
        }
    }

    override fun serialize(encoder: Encoder, value: LocalDate?) {
        if (value == null) {
            (encoder as JsonEncoder).encodeJsonElement(JsonNull)
        } else {
            // LocalDate.toString() is TMDB's "yyyy-MM-dd" wire format.
            encoder.encodeString(value.toString())
        }
    }
}
