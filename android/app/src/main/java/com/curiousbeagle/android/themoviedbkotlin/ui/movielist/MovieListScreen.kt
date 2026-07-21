package com.curiousbeagle.android.themoviedbkotlin.ui.movielist

import android.content.res.Configuration
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.tooling.preview.Devices
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.curiousbeagle.android.themoviedbkotlin.R
import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.NetworkMonitor
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.LoadState
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.SearchState
import com.curiousbeagle.android.themoviedbkotlin.ui.theme.TheMovieDBKotlinTheme
import java.time.LocalDate

/**
 * The port of MovieListView: popular movies plus movie/TV search.
 * Stateful entry point — collects the view model and delegates to the
 * stateless overload below, which previews render directly.
 */
@Composable
fun MovieListScreen(
    viewModel: MovieListViewModel,
    onItemClick: (MediaItem) -> Unit,
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val searchState by viewModel.searchState.collectAsStateWithLifecycle()
    val searchQuery by viewModel.searchQuery.collectAsStateWithLifecycle()
    val movies by viewModel.movies.collectAsStateWithLifecycle()
    val searchResults by viewModel.searchResults.collectAsStateWithLifecycle()
    val isOnline by viewModel.isOnline.collectAsStateWithLifecycle()
    val banner by viewModel.banner.collectAsStateWithLifecycle()

    val context = LocalContext.current
    LaunchedEffect(Unit) {
        if (viewModel.state.value == LoadState.Idle) viewModel.loadMovies()
    }
    LaunchedEffect(Unit) {
        NetworkMonitor.connectivityUpdates(context).collect(viewModel::updateConnectivity)
    }

    MovieListScreen(
        state = state,
        searchState = searchState,
        searchQuery = searchQuery,
        movies = movies,
        searchResults = searchResults,
        isOnline = isOnline,
        banner = banner,
        onQueryChange = viewModel::onQueryChange,
        onSearch = viewModel::search,
        onClearSearch = viewModel::clearSearch,
        onRetryBanner = viewModel::retryBanner,
        onItemClick = onItemClick,
    )
}

/** Stateless layer: a pure function of its inputs, previewable without a view model. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MovieListScreen(
    state: LoadState,
    searchState: SearchState,
    searchQuery: String,
    movies: List<Movie>,
    searchResults: List<MediaItem>,
    isOnline: Boolean,
    banner: MovieListViewModel.BannerError? = null,
    onQueryChange: (String) -> Unit = {},
    onSearch: () -> Unit = {},
    onClearSearch: () -> Unit = {},
    onRetryBanner: () -> Unit = {},
    onItemClick: (MediaItem) -> Unit = {},
) {
    val canSearch = isOnline && searchQuery.isNotBlank()
    val focusManager = LocalFocusManager.current

    fun startSearch() {
        if (!canSearch) return
        focusManager.clearFocus()
        onSearch()
    }

    Scaffold(
        topBar = {
            TopAppBar(title = {
                Text(
                    stringResource(
                        if (searchState == SearchState.Idle) R.string.popular_movies_title
                        else R.string.search_title
                    )
                )
            })
        },
    ) { innerPadding ->
        Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
            Column {
                SearchBar(
                    query = searchQuery,
                    canSearch = canSearch,
                    onQueryChange = onQueryChange,
                    onSearch = ::startSearch,
                    onClear = onClearSearch,
                )
                when (searchState) {
                    SearchState.Idle -> PopularContent(state, movies, onItemClick)
                    SearchState.Searching -> LoadingIndicator(stringResource(R.string.searching))
                    SearchState.Results -> MediaList(searchResults, onItemClick)

                    is SearchState.NoResults -> StatusMessage(
                        title = stringResource(R.string.no_results_title),
                        message = stringResource(R.string.no_results_message, searchState.query),
                    ) {
                        Button(onClick = onClearSearch) { Text(stringResource(R.string.back_to_popular)) }
                        OutlinedButton(onClick = onClearSearch) { Text(stringResource(R.string.new_search)) }
                    }

                    // The banner above carries the message and Retry; this is
                    // the neutral backdrop plus a way back to browsing.
                    is SearchState.Failed -> StatusMessage(
                        title = stringResource(R.string.search_failed_title),
                        message = errorMessage(searchState.kind),
                    ) {
                        OutlinedButton(onClick = onClearSearch) { Text(stringResource(R.string.back_to_popular)) }
                    }
                }
            }
            AnimatedVisibility(
                visible = banner != null,
                modifier = Modifier.align(Alignment.TopCenter),
                enter = slideInVertically { -it } + fadeIn(),
                exit = slideOutVertically { -it } + fadeOut(),
            ) {
                banner?.let { ErrorBanner(it.kind, onRetryBanner) }
            }
        }
    }
}

/**
 * The port of FavoritesView: every favorited movie and show, newest first.
 * Stateful entry point over the stateless overload below.
 */
@Composable
fun FavoritesScreen(
    viewModel: MovieListViewModel,
    onItemClick: (MediaItem) -> Unit,
) {
    val favorites by viewModel.favoriteItems.collectAsStateWithLifecycle()
    FavoritesScreen(favorites = favorites, onItemClick = onItemClick)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FavoritesScreen(
    favorites: List<MediaItem>,
    onItemClick: (MediaItem) -> Unit = {},
) {
    Scaffold(
        topBar = { TopAppBar(title = { Text(stringResource(R.string.favorites_title)) }) },
    ) { innerPadding ->
        Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
            if (favorites.isEmpty()) {
                StatusMessage(
                    title = stringResource(R.string.no_favorites_title),
                    message = stringResource(R.string.no_favorites_message),
                ) {}
            } else {
                LazyColumn(modifier = Modifier.fillMaxSize()) {
                    items(favorites, key = MediaItem::id) { item ->
                        MediaRow(item, isFavorite = true, onClick = { onItemClick(item) })
                        HorizontalDivider(modifier = Modifier.padding(start = 88.dp))
                    }
                }
            }
        }
    }
}

@Composable
private fun SearchBar(
    query: String,
    canSearch: Boolean,
    onQueryChange: (String) -> Unit,
    onSearch: () -> Unit,
    onClear: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        OutlinedTextField(
            value = query,
            onValueChange = onQueryChange,
            modifier = Modifier.weight(1f),
            placeholder = { Text(stringResource(R.string.search_placeholder)) },
            leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
            trailingIcon = {
                if (query.isNotEmpty()) {
                    IconButton(onClick = onClear) {
                        Icon(Icons.Filled.Close, contentDescription = stringResource(R.string.clear_search))
                    }
                }
            },
            singleLine = true,
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = { onSearch() }),
        )
        Button(onClick = onSearch, enabled = canSearch) {
            Text(stringResource(R.string.search_button))
        }
    }
}

@Composable
private fun PopularContent(
    state: LoadState,
    movies: List<Movie>,
    onItemClick: (MediaItem) -> Unit,
) {
    when (state) {
        LoadState.Idle, LoadState.Loading -> LoadingIndicator(stringResource(R.string.loading_movies))
        // The banner above carries the message and Retry.
        is LoadState.Failed -> StatusMessage(
            title = stringResource(R.string.load_failed_title),
            message = errorMessage(state.kind),
        ) {}

        LoadState.Loaded -> MediaList(movies.map(MediaItem::MovieItem), onItemClick)
    }
}

/**
 * Maps error categories to the localized copy users see. Raw error text
 * never renders; every failure funnels through one of these three strings.
 */
@Composable
fun errorMessage(kind: MovieListViewModel.ErrorKind): String = stringResource(
    when (kind) {
        MovieListViewModel.ErrorKind.OFFLINE -> R.string.error_offline
        MovieListViewModel.ErrorKind.SERVER -> R.string.error_server
        MovieListViewModel.ErrorKind.GENERIC -> R.string.error_generic
    }
)

@Composable
private fun MediaList(items: List<MediaItem>, onItemClick: (MediaItem) -> Unit) {
    LazyColumn(modifier = Modifier.fillMaxSize()) {
        items(items, key = MediaItem::id) { item ->
            MediaRow(item, onClick = { onItemClick(item) })
            HorizontalDivider(modifier = Modifier.padding(start = 88.dp))
        }
    }
}

@Composable
private fun LoadingIndicator(label: String) {
    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        CircularProgressIndicator()
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 12.dp),
        )
    }
}

@Composable
private fun StatusMessage(
    title: String,
    message: String,
    actions: @Composable () -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxSize().padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(title, style = MaterialTheme.typography.titleLarge)
        Text(
            text = message,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp),
        )
        actions()
    }
}

/**
 * The single error surface: a red banner with the friendly message and a
 * Retry button that re-runs the failed request. Persists until retried
 * successfully or a later request succeeds.
 */
@Composable
private fun ErrorBanner(kind: MovieListViewModel.ErrorKind, onRetry: () -> Unit) {
    Surface(
        color = MaterialTheme.colorScheme.error,
        shape = MaterialTheme.shapes.medium,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 8.dp),
    ) {
        Row(
            modifier = Modifier.padding(start = 16.dp, end = 4.dp, top = 2.dp, bottom = 2.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(
                imageVector = Icons.Filled.Warning,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onError,
            )
            Text(
                text = errorMessage(kind),
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.onError,
                modifier = Modifier.weight(1f),
            )
            TextButton(onClick = onRetry) {
                Text(
                    text = stringResource(R.string.retry),
                    color = MaterialTheme.colorScheme.onError,
                    style = MaterialTheme.typography.labelLarge,
                )
            }
        }
    }
}

// MARK: Previews — the RootView preview set: default, dark, XL type, tablet.

private val previewMovies = listOf(
    Movie.sample,
    Movie.sample.copy(
        id = 9998,
        title = "Another Sample Movie",
        voteAverage = 8.3,
        releaseDate = LocalDate.of(2023, 3, 22),
    ),
    Movie.sample.copy(
        id = 9997,
        title = "Sparse Sample (no poster, no date)",
        posterPath = null,
        releaseDate = null,
    ),
)

@Preview(name = "Phone", showBackground = true)
@Composable
private fun MovieListPreview() {
    TheMovieDBKotlinTheme {
        MovieListScreen(
            state = LoadState.Loaded,
            searchState = SearchState.Idle,
            searchQuery = "",
            movies = previewMovies,
            searchResults = emptyList(),
            isOnline = true,
        )
    }
}

@Preview(name = "Phone · Dark", showBackground = true, uiMode = Configuration.UI_MODE_NIGHT_YES)
@Composable
private fun MovieListDarkPreview() {
    TheMovieDBKotlinTheme {
        MovieListScreen(
            state = LoadState.Loaded,
            searchState = SearchState.Idle,
            searchQuery = "",
            movies = previewMovies,
            searchResults = emptyList(),
            isOnline = true,
        )
    }
}

@Preview(name = "Phone · XL Type", showBackground = true, fontScale = 2f)
@Composable
private fun MovieListLargeTypePreview() {
    TheMovieDBKotlinTheme {
        MovieListScreen(
            state = LoadState.Loaded,
            searchState = SearchState.Idle,
            searchQuery = "",
            movies = previewMovies,
            searchResults = emptyList(),
            isOnline = true,
        )
    }
}

@Preview(name = "Tablet", showBackground = true, device = Devices.TABLET)
@Composable
private fun MovieListTabletPreview() {
    TheMovieDBKotlinTheme {
        MovieListScreen(
            state = LoadState.Loaded,
            searchState = SearchState.Idle,
            searchQuery = "",
            movies = previewMovies,
            searchResults = emptyList(),
            isOnline = true,
        )
    }
}

@Preview(name = "Search results", showBackground = true)
@Composable
private fun SearchResultsPreview() {
    TheMovieDBKotlinTheme {
        MovieListScreen(
            state = LoadState.Loaded,
            searchState = SearchState.Results,
            searchQuery = "sample",
            movies = emptyList(),
            searchResults = listOf(
                MediaItem.MovieItem(Movie.sample),
                MediaItem.TvItem(TvShow.sample),
            ),
            isOnline = true,
        )
    }
}

@Preview(name = "Favorites", showBackground = true)
@Composable
private fun FavoritesPreview() {
    TheMovieDBKotlinTheme {
        FavoritesScreen(
            favorites = listOf(
                MediaItem.TvItem(TvShow.sample),
                MediaItem.MovieItem(Movie.sample),
            ),
        )
    }
}
