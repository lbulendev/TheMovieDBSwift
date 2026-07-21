package com.curiousbeagle.android.themoviedbkotlin.data

/** Composes full TMDB image URLs from the relative paths the API returns. */
object TmdbImage {
    private const val BASE = "https://image.tmdb.org/t/p/"

    const val POSTER_SIZE = "w500"
    const val BACKDROP_SIZE = "w780"

    fun url(path: String?, size: String): String? = path?.let { BASE + size + it }
}
