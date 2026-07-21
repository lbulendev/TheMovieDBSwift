package com.curiousbeagle.android.themoviedbkotlin.data

import java.io.IOException

/**
 * The failures the UI distinguishes, mirroring the iOS NetworkError cases.
 * Messages are user-presentable; they surface directly in failure states.
 */
sealed class TmdbException(message: String, cause: Throwable? = null) : Exception(message, cause) {
    class Http(val statusCode: Int) :
        TmdbException("The request failed (HTTP $statusCode).")

    class Decoding(cause: Throwable) :
        TmdbException("The response could not be read.", cause)

    class Network(cause: IOException) :
        TmdbException("The network connection was lost.", cause)
}
