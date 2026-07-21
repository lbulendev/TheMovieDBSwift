package com.curiousbeagle.android.themoviedbkotlin.ui.movielist

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.curiousbeagle.android.themoviedbkotlin.data.FavoritesStore
import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.MovieDetails
import com.curiousbeagle.android.themoviedbkotlin.data.MovieRepository
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.data.TvShowDetails
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class MovieListViewModel(
    private val repository: MovieRepository,
    private val favoritesStore: FavoritesStore,
    private val bannerDurationMillis: Long = 3_000,
) : ViewModel() {

    sealed interface LoadState {
        data object Idle : LoadState
        data object Loading : LoadState
        data object Loaded : LoadState
        data class Failed(val message: String) : LoadState
    }

    sealed interface SearchState {
        /** No search active — the popular list is showing. */
        data object Idle : SearchState
        data object Searching : SearchState
        data object Results : SearchState
        data class NoResults(val query: String) : SearchState
        data class Failed(val message: String) : SearchState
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
     * A transient failure message shown as a banner over an already-loaded
     * list (e.g. a failed refresh). Auto-clears after bannerDurationMillis.
     */
    private val _bannerMessage = MutableStateFlow<String?>(null)
    val bannerMessage: StateFlow<String?> = _bannerMessage.asStateFlow()

    /**
     * Snapshots of favorited items, newest first, persisted as JSON — so the
     * Favorites tab renders movies AND TV shows without needing them in any
     * currently loaded list. Ids stay namespaced ("movie-603" / "tv-603")
     * because TMDB's movie and TV catalogs can collide.
     */
    private val _favoriteItems = MutableStateFlow<List<MediaItem>>(emptyList())
    val favoriteItems: StateFlow<List<MediaItem>> = _favoriteItems.asStateFlow()

    private var bannerDismissJob: Job? = null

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
            } catch (e: Exception) {
                val message = e.message ?: "Something went wrong."
                if (_movies.value.isEmpty()) {
                    _state.value = LoadState.Failed(message)
                } else {
                    showTransientError(message)
                }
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
            } catch (e: Exception) {
                _searchResults.value = emptyList()
                _searchState.value = SearchState.Failed(e.message ?: "Something went wrong.")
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
        data class Failed(val message: String) : DetailsLoadState
    }

    sealed interface TvDetailsLoadState {
        data object Loading : TvDetailsLoadState
        data class Loaded(val details: TvShowDetails) : TvDetailsLoadState
        data class Failed(val message: String) : TvDetailsLoadState
    }

    /**
     * Fetches full details (with credits) for a tapped movie. Returned
     * rather than stored: detail state belongs to the pushed screen, not
     * the shared list.
     */
    suspend fun fetchDetails(movie: Movie): DetailsLoadState =
        try {
            DetailsLoadState.Loaded(repository.movieDetails(movie.id))
        } catch (e: Exception) {
            DetailsLoadState.Failed(e.message ?: "Something went wrong.")
        }

    /** Fetches series details (with credits) for a tapped TV show. */
    suspend fun fetchDetails(show: TvShow): TvDetailsLoadState =
        try {
            TvDetailsLoadState.Loaded(repository.tvShowDetails(show.id))
        } catch (e: Exception) {
            TvDetailsLoadState.Failed(e.message ?: "Something went wrong.")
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

    private fun showTransientError(message: String) {
        bannerDismissJob?.cancel()
        _bannerMessage.value = message
        bannerDismissJob = viewModelScope.launch {
            delay(bannerDurationMillis)
            _bannerMessage.value = null
        }
    }
}
