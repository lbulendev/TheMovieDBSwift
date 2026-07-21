package com.curiousbeagle.android.themoviedbkotlin.ui.details

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.TextButton
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import android.content.res.Configuration
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil3.compose.AsyncImage
import com.curiousbeagle.android.themoviedbkotlin.R
import com.curiousbeagle.android.themoviedbkotlin.data.CastMember
import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.data.Movie
import com.curiousbeagle.android.themoviedbkotlin.data.MovieDetails
import com.curiousbeagle.android.themoviedbkotlin.data.TvShow
import com.curiousbeagle.android.themoviedbkotlin.data.TvShowDetails
import com.curiousbeagle.android.themoviedbkotlin.ui.theme.TheMovieDBKotlinTheme
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.DetailsLoadState
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.errorMessage
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel.TvDetailsLoadState
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/**
 * The port of MovieDetailView. Stateful entry point — fetches details and
 * favorite state, then delegates to the stateless overload previews render.
 */
@Composable
fun MovieDetailScreen(
    movie: Movie,
    viewModel: MovieListViewModel,
    onBack: () -> Unit,
) {
    var detailsState by remember { mutableStateOf<DetailsLoadState>(DetailsLoadState.Loading) }
    var attempt by remember { mutableIntStateOf(0) }
    LaunchedEffect(movie.id, attempt) {
        detailsState = DetailsLoadState.Loading
        detailsState = viewModel.fetchDetails(movie)
    }
    val favorites by viewModel.favoriteItems.collectAsStateWithLifecycle()
    val item = MediaItem.MovieItem(movie)

    MovieDetailScreen(
        movie = movie,
        detailsState = detailsState,
        isFavorite = favorites.any { it.id == item.id },
        onToggleFavorite = { viewModel.toggleFavorite(item) },
        onRetryCredits = { attempt++ },
        onBack = onBack,
    )
}

/** Stateless layer: a pure function of its inputs. */
@Composable
fun MovieDetailScreen(
    movie: Movie,
    detailsState: DetailsLoadState,
    isFavorite: Boolean,
    onToggleFavorite: () -> Unit = {},
    onRetryCredits: () -> Unit = {},
    onBack: () -> Unit = {},
) {
    // Prefer the details response's backdrop (it can exist when the list
    // payload's was null); fall back to what the list already had.
    val backdropUrl = (detailsState as? DetailsLoadState.Loaded)?.details?.backdropUrl
        ?: movie.backdropUrl

    DetailScaffold(title = movie.title, onBack = onBack) {
        Backdrop(backdropUrl)
        DetailHeader(
            title = movie.title,
            originalTitle = movie.originalTitle,
            date = movie.releaseDate,
            voteAverage = movie.voteAverage,
            voteCount = movie.voteCount,
            language = movie.originalLanguage,
        )
        FavoriteButton(isFavorite, onToggleFavorite)
        OverviewSection(movie.overview)
        when (val state = detailsState) {
            DetailsLoadState.Loading -> CreditsLoading()
            is DetailsLoadState.Failed -> CreditsFailed(state.kind, onRetryCredits)
            is DetailsLoadState.Loaded -> {
                state.details.director?.let { NamesSection(stringResource(R.string.director), it) }
                CastRail(state.details.topCast)
            }
        }
    }
}

/** The port of TVShowDetailView. Stateful entry point over the stateless overload. */
@Composable
fun TvShowDetailScreen(
    show: TvShow,
    viewModel: MovieListViewModel,
    onBack: () -> Unit,
) {
    var detailsState by remember { mutableStateOf<TvDetailsLoadState>(TvDetailsLoadState.Loading) }
    var attempt by remember { mutableIntStateOf(0) }
    LaunchedEffect(show.id, attempt) {
        detailsState = TvDetailsLoadState.Loading
        detailsState = viewModel.fetchDetails(show)
    }
    val favorites by viewModel.favoriteItems.collectAsStateWithLifecycle()
    val item = MediaItem.TvItem(show)

    TvShowDetailScreen(
        show = show,
        detailsState = detailsState,
        isFavorite = favorites.any { it.id == item.id },
        onToggleFavorite = { viewModel.toggleFavorite(item) },
        onRetryCredits = { attempt++ },
        onBack = onBack,
    )
}

/** Stateless layer: a pure function of its inputs. */
@Composable
fun TvShowDetailScreen(
    show: TvShow,
    detailsState: TvDetailsLoadState,
    isFavorite: Boolean,
    onToggleFavorite: () -> Unit = {},
    onRetryCredits: () -> Unit = {},
    onBack: () -> Unit = {},
) {
    val loaded = detailsState as? TvDetailsLoadState.Loaded
    val backdropUrl = loaded?.details?.backdropUrl ?: show.backdropUrl

    DetailScaffold(title = show.name, onBack = onBack) {
        Backdrop(backdropUrl)
        DetailHeader(
            title = show.name,
            originalTitle = show.originalName,
            date = show.firstAirDate,
            voteAverage = show.voteAverage,
            voteCount = show.voteCount,
            language = show.originalLanguage,
        )
        loaded?.details?.seasonsSummary?.let { summary ->
            Text(
                text = summary,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
        }
        FavoriteButton(isFavorite, onToggleFavorite)
        OverviewSection(show.overview)
        when (val state = detailsState) {
            TvDetailsLoadState.Loading -> CreditsLoading()
            is TvDetailsLoadState.Failed -> CreditsFailed(state.kind, onRetryCredits)
            is TvDetailsLoadState.Loaded -> {
                state.details.creators?.let { NamesSection(stringResource(R.string.created_by), it) }
                CastRail(state.details.topCast)
            }
        }
    }
}

@Composable
private fun FavoriteButton(isFavorite: Boolean, onToggle: () -> Unit) {
    Button(
        onClick = onToggle,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp),
    ) {
        Icon(
            imageVector = if (isFavorite) Icons.Filled.Favorite else Icons.Filled.FavoriteBorder,
            contentDescription = null,
            modifier = Modifier.size(18.dp),
        )
        Text(
            text = stringResource(
                if (isFavorite) R.string.remove_from_favorites else R.string.add_to_favorites
            ),
            modifier = Modifier.padding(start = 8.dp),
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun DetailScaffold(
    title: String,
    onBack: () -> Unit,
    content: @Composable () -> Unit,
) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(title, maxLines = 1) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(
                            Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = stringResource(R.string.back),
                        )
                    }
                },
            )
        },
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .padding(innerPadding)
                .verticalScroll(rememberScrollState())
                .padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            content()
        }
    }
}

@Composable
private fun Backdrop(url: String?) {
    AsyncImage(
        model = url,
        contentDescription = null,
        contentScale = ContentScale.Crop,
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(16f / 9f)
            .background(MaterialTheme.colorScheme.surfaceVariant),
    )
}

@Composable
private fun DetailHeader(
    title: String,
    originalTitle: String,
    date: LocalDate?,
    voteAverage: Double,
    voteCount: Int,
    language: String,
) {
    Column(
        modifier = Modifier.padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(title, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
        if (originalTitle != title) {
            Text(
                text = originalTitle,
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Row(
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            date?.let {
                MetadataLabel(
                    text = it.format(DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM)),
                ) {
                    Icon(
                        Icons.Filled.DateRange,
                        contentDescription = null,
                        modifier = Modifier.size(16.dp),
                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
            MetadataLabel(
                text = String.format(Locale.getDefault(), "%.1f (%d)", voteAverage, voteCount),
            ) {
                Icon(
                    Icons.Filled.Star,
                    contentDescription = null,
                    modifier = Modifier.size(16.dp),
                    tint = MaterialTheme.colorScheme.tertiary,
                )
            }
            MetadataLabel(text = language.uppercase())
        }
    }
}

@Composable
private fun MetadataLabel(text: String, icon: (@Composable () -> Unit)? = null) {
    Row(
        horizontalArrangement = Arrangement.spacedBy(4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        icon?.invoke()
        Text(
            text = text,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun OverviewSection(overview: String) {
    Column(
        modifier = Modifier.padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(stringResource(R.string.overview), style = MaterialTheme.typography.titleMedium)
        Text(
            text = if (overview.isEmpty()) stringResource(R.string.no_overview) else overview,
            style = MaterialTheme.typography.bodyMedium,
        )
    }
}

@Composable
private fun NamesSection(header: String, names: String) {
    Column(
        modifier = Modifier.padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(header, style = MaterialTheme.typography.titleMedium)
        Text(names, style = MaterialTheme.typography.bodyMedium)
    }
}

@Composable
private fun CreditsLoading() {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
        horizontalArrangement = Arrangement.Center,
    ) {
        CircularProgressIndicator(modifier = Modifier.size(24.dp))
        Text(
            text = stringResource(R.string.loading_credits),
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(start = 8.dp),
        )
    }
}

@Composable
private fun CreditsFailed(kind: MovieListViewModel.ErrorKind, onRetry: () -> Unit) {
    Row(
        modifier = Modifier.padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            Icons.Filled.Warning,
            contentDescription = null,
            modifier = Modifier.size(16.dp),
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Text(
            text = errorMessage(kind),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.weight(1f),
        )
        TextButton(onClick = onRetry) {
            Text(stringResource(R.string.try_again), style = MaterialTheme.typography.labelMedium)
        }
    }
}

@Composable
private fun CastRail(cast: List<CastMember>) {
    if (cast.isEmpty()) return
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(
            stringResource(R.string.cast),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(horizontal = 16.dp),
        )
        LazyRow(
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 16.dp),
        ) {
            items(cast, key = CastMember::creditId) { member ->
                CastMemberItem(member)
            }
        }
    }
}

// MARK: Previews

@Preview(name = "Movie", showBackground = true)
@Composable
private fun MovieDetailPreview() {
    TheMovieDBKotlinTheme {
        MovieDetailScreen(
            movie = Movie.sample,
            detailsState = DetailsLoadState.Loaded(MovieDetails.sample),
            isFavorite = true,
        )
    }
}

@Preview(name = "Movie · Dark", showBackground = true, uiMode = Configuration.UI_MODE_NIGHT_YES)
@Composable
private fun MovieDetailDarkPreview() {
    TheMovieDBKotlinTheme {
        MovieDetailScreen(
            movie = Movie.sample,
            detailsState = DetailsLoadState.Loaded(MovieDetails.sample),
            isFavorite = false,
        )
    }
}

@Preview(name = "Movie · Credits loading", showBackground = true)
@Composable
private fun MovieDetailLoadingPreview() {
    TheMovieDBKotlinTheme {
        MovieDetailScreen(
            movie = Movie.sample,
            detailsState = DetailsLoadState.Loading,
            isFavorite = false,
        )
    }
}

@Preview(name = "TV", showBackground = true)
@Composable
private fun TvShowDetailPreview() {
    TheMovieDBKotlinTheme {
        TvShowDetailScreen(
            show = TvShow.sample,
            detailsState = TvDetailsLoadState.Loaded(TvShowDetails.sample),
            isFavorite = false,
        )
    }
}

/** One entry in the horizontal cast rail: circular headshot, name, role. */
@Composable
private fun CastMemberItem(member: CastMember) {
    Column(
        modifier = Modifier.width(96.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        AsyncImage(
            model = member.profileUrl,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier
                .size(72.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.surfaceVariant),
        )
        Text(
            text = member.name,
            style = MaterialTheme.typography.labelMedium,
            textAlign = TextAlign.Center,
        )
        member.character?.takeIf { it.isNotEmpty() }?.let { character ->
            Text(
                text = character,
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
            )
        }
    }
}
