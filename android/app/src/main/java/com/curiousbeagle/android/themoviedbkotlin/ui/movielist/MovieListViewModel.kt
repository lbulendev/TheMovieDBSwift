package com.curiousbeagle.android.themoviedbkotlin.ui.movielist

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.curiousbeagle.android.themoviedbkotlin.data.FavoritesStore
import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.MovieDetails
import com.curiousbeagle.android.themoviedbkotlin.data.MovieRepository
import com.curiousbeagle.android.themoviedbkotlin.data.TmdbException
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.data.TvShowDetails
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class MovieListViewModel(
    private val repository: MovieRepository,
    private val favoritesStore: FavoritesStore,
) : ViewModel() {

    /**
     * The user-presentable category of a failure. The UI maps each case to
     * a localized message; raw transport errors never reach the screen.
     */
    enum class ErrorKind {
        OFFLINE, SERVER, GENERIC;

        companion object {
            /**
             * Buckets any thrown error. Unknown errors land in GENERIC, so
             * nothing under the hood ever leaks to the user.
             */
            fun classify(error: Throwable): ErrorKind = when (error) {
                is TmdbException.Network -> OFFLINE
                is TmdbException.Http, is TmdbException.Decoding -> SERVER
                else -> GENERIC
            }
        }
    }

    /** A failed request the banner can retry. */
    data class BannerError(val kind: ErrorKind, val operation: Operation) {
        sealed interface Operation {
            data object Load : Operation
            data class Search(val query: String) : Operation
        }
    }

    sealed interface LoadState {
        data object Idle : LoadState
        data object Loading : LoadState
        data object Loaded : LoadState
        data class Failed(val kind: ErrorKind) : LoadState
    }

    sealed interface SearchState {
        /** No search active — the popular list is showing. */
        data object Idle : SearchState
        data object Searching : SearchState
        data object Results : SearchState
        data class NoResults(val query: String) : SearchState
        data class Failed(val kind: ErrorKind) : SearchState
    }

    private val _movies = MutableStateFlow<List<Movie>>(emptyList())
    val movies: StateFlow<List<Movie>> = _movies.asStateFlow()

    private val _state = MutableStateFlow<LoadState>(LoadState.Idle)
    val state: StateFlow<LoadState> = _state.asStateFlow()

    private val _searchQuery = MutableStateFlow("")
    val searchQuery: StateFlow<String> = _searchQuery.asStateFlow()

    private val _searchState = MutableStateFlow<SearchState>(SearchState.Idle)
    val searchState: StateFlow<SearchState> = _searchState.asStateFlow()

    private val _searchResults = MutableStateFlow<List<MediaItem>>(emptyList())
    val searchResults: StateFlow<List<MediaItem>> = _searchResults.asStateFlow()

    /**
     * Mirrors device connectivity (fed by NetworkMonitor from the UI layer);
     * searching is disabled while offline.
     */
    private val _isOnline = MutableStateFlow(true)
    val isOnline: StateFlow<Boolean> = _isOnline.asStateFlow()

    /**
     * The failed request currently shown as a red banner. Persists until
     * the user retries successfully or a later request succeeds.
     */
    private val _banner = MutableStateFlow<BannerError?>(null)
    val banner: StateFlow<BannerError?> = _banner.asStateFlow()

    /**
     * Snapshots of favorited items, newest first, persisted as JSON — so the
     * Favorites tab renders movies AND TV shows without needing them in any
     * currently loaded list. Ids stay namespaced ("movie-603" / "tv-603")
     * because TMDB's movie and TV catalogs can collide.
     */
    private val _favoriteItems = MutableStateFlow<List<MediaItem>>(emptyList())
    val favoriteItems: StateFlow<List<MediaItem>> = _favoriteItems.asStateFlow()

    init {
        viewModelScope.launch {
            _favoriteItems.value = favoritesStore.load()
        }
    }

    val canSearch: Boolean
        get() = _isOnline.value && trimmedQuery.isNotEmpty()

    private val trimmedQuery: String
        get() = _searchQuery.value.trim()

    fun onQueryChange(query: String) {
        _searchQuery.value = query
    }

    fun loadMovies() {
        viewModelScope.launch {
            // Only blank the screen for the initial load; a refresh keeps the
            // current list visible until new results (or an error) arrive.
            if (_movies.value.isEmpty()) {
                _state.value = LoadState.Loading
            }
            try {
                _movies.value = repository.discoverMovies()
                _state.value = LoadState.Loaded
                _banner.value = null
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                val kind = ErrorKind.classify(e)
                _state.value =
                    if (_movies.value.isEmpty()) LoadState.Failed(kind) else LoadState.Loaded
                _banner.value = BannerError(kind, BannerError.Operation.Load)
            }
        }
    }

    fun search() {
        if (!canSearch) return
        val query = trimmedQuery
        viewModelScope.launch {
            _searchState.value = SearchState.Searching
            try {
                val results = repository.searchAll(query)
                _searchResults.value = results
                _searchState.value =
                    if (results.isEmpty()) SearchState.NoResults(query) else SearchState.Results
                _banner.value = null
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                val kind = ErrorKind.classify(e)
                _searchResults.value = emptyList()
                _searchState.value = SearchState.Failed(kind)
                _banner.value = BannerError(kind, BannerError.Operation.Search(query))
            }
        }
    }

    /** Re-runs whichever request the banner is reporting. */
    fun retryBanner() {
        when (val operation = _banner.value?.operation) {
            null -> Unit
            BannerError.Operation.Load -> loadMovies()
            is BannerError.Operation.Search -> {
                _searchQuery.value = operation.query
                search()
            }
        }
    }

    /** Leaves search mode and returns to the popular list. */
    fun clearSearch() {
        _searchQuery.value = ""
        _searchResults.value = emptyList()
        _searchState.value = SearchState.Idle
    }

    fun updateConnectivity(isOnline: Boolean) {
        _isOnline.value = isOnline
    }

    // MARK: Favorites

    fun isFavorite(item: MediaItem): Boolean =
        _favoriteItems.value.any { it.id == item.id }

    fun isFavorite(movie: Movie): Boolean = isFavorite(MediaItem.MovieItem(movie))

    fun toggleFavorite(item: MediaItem) {
        val current = _favoriteItems.value
        _favoriteItems.value =
            if (current.any { it.id == item.id }) {
                current.filterNot { it.id == item.id }
            } else {
                // Newest first, matching the iOS favorites ordering.
                listOf(item) + current
            }
        viewModelScope.launch {
            favoritesStore.save(_favoriteItems.value)
        }
    }

    fun toggleFavorite(movie: Movie) = toggleFavorite(MediaItem.MovieItem(movie))

    // MARK: Details

    sealed interface DetailsLoadState {
        data object Loading : DetailsLoadState
        data class Loaded(val details: MovieDetails) : DetailsLoadState
        data class Failed(val kind: ErrorKind) : DetailsLoadState
    }

    sealed interface TvDetailsLoadState {
        data object Loading : TvDetailsLoadState
        data class Loaded(val details: TvShowDetails) : TvDetailsLoadState
        data class Failed(val kind: ErrorKind) : TvDetailsLoadState
    }

    /**
     * Fetches full details (with credits) for a tapped movie. Returned
     * rather than stored: detail state belongs to the pushed screen, not
     * the shared list.
     */
    suspend fun fetchDetails(movie: Movie): DetailsLoadState =
        try {
            DetailsLoadState.Loaded(repository.movieDetails(movie.id))
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            DetailsLoadState.Failed(ErrorKind.classify(e))
        }

    /** Fetches series details (with credits) for a tapped TV show. */
    suspend fun fetchDetails(show: TvShow): TvDetailsLoadState =
        try {
            TvDetailsLoadState.Loaded(repository.tvShowDetails(show.id))
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            TvDetailsLoadState.Failed(ErrorKind.classify(e))
        }

    // Navigation carries ids; detail destinations resolve them against the
    // lists already in memory (a tapped row always came from one of them).

    fun movieById(id: Int): Movie? =
        _movies.value.firstOrNull { it.id == id }
            ?: (_searchResults.value + _favoriteItems.value).firstNotNullOfOrNull {
                (it as? MediaItem.MovieItem)?.movie?.takeIf { movie -> movie.id == id }
            }

    fun tvShowById(id: Int): TvShow? =
        (_searchResults.value + _favoriteItems.value).firstNotNullOfOrNull {
            (it as? MediaItem.TvItem)?.show?.takeIf { show -> show.id == id }
        }

}
