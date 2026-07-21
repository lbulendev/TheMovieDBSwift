package com.curiousbeagle.android.themoviedbkotlin.data

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import kotlinx.coroutines.flow.first
import kotlinx.serialization.builtins.ListSerializer

/**
 * Persists favorited items as full JSON snapshots in TMDB wire format —
 * the same tagged shape the network decoder reads, so one coding path
 * serves both. The DataStore analog of the iOS UserDefaults storage,
 * including its key name.
 */
class FavoritesStore(private val dataStore: DataStore<Preferences>) {

    suspend fun load(): List<MediaItem> {
        val raw = dataStore.data.first()[KEY] ?: return emptyList()
        // A corrupt payload degrades to no favorites rather than a crash.
        return runCatching {
            TmdbClient.json.decodeFromString(SERIALIZER, raw)
        }.getOrElse { emptyList() }
    }

    suspend fun save(items: List<MediaItem>) {
        dataStore.edit { preferences ->
            preferences[KEY] = TmdbClient.json.encodeToString(SERIALIZER, items)
        }
    }

    private companion object {
        val KEY = stringPreferencesKey("favoriteItemsV2")
        val SERIALIZER = ListSerializer(MediaItemSerializer)
    }
}
