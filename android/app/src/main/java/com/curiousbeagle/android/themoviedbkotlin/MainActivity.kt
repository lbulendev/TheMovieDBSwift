package com.curiousbeagle.android.themoviedbkotlin

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Home
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.layout.padding
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.navigation.NavDestination.Companion.hasRoute
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import androidx.navigation.toRoute
import com.curiousbeagle.android.themoviedbkotlin.data.MediaItem
import com.curiousbeagle.android.themoviedbkotlin.ui.details.MovieDetailScreen
import com.curiousbeagle.android.themoviedbkotlin.ui.details.TvShowDetailScreen
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.FavoritesScreen
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListScreen
import com.curiousbeagle.android.themoviedbkotlin.ui.movielist.MovieListViewModel
import com.curiousbeagle.android.themoviedbkotlin.ui.theme.TheMovieDBKotlinTheme
import kotlinx.serialization.Serializable

// Routes carry ids, not payloads; detail destinations resolve the tapped
// item from the shared view model's already-loaded lists.
@Serializable
private data object MovieListRoute

@Serializable
private data object FavoritesRoute

@Serializable
private data class MovieDetailRoute(val id: Int)

@Serializable
private data class TvDetailRoute(val id: Int)

class MainActivity : ComponentActivity() {

    private val viewModel: MovieListViewModel by viewModels {
        viewModelFactory {
            initializer {
                val app = application as TheMovieDbApplication
                MovieListViewModel(app.movieRepository, app.favoritesStore)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            TheMovieDBKotlinTheme {
                val navController = rememberNavController()
                val backStackEntry by navController.currentBackStackEntryAsState()
                val destination = backStackEntry?.destination
                val onMoviesTab = destination?.hasRoute<MovieListRoute>() == true
                val onFavoritesTab = destination?.hasRoute<FavoritesRoute>() == true

                fun openItem(item: MediaItem) {
                    when (item) {
                        is MediaItem.MovieItem ->
                            navController.navigate(MovieDetailRoute(item.movie.id))
                        is MediaItem.TvItem ->
                            navController.navigate(TvDetailRoute(item.show.id))
                    }
                }

                Scaffold(
                    bottomBar = {
                        // The RootView tab bar analog; detail screens sit above it.
                        if (onMoviesTab || onFavoritesTab) {
                            NavigationBar {
                                NavigationBarItem(
                                    selected = onMoviesTab,
                                    onClick = { navController.switchTab(MovieListRoute) },
                                    icon = { Icon(Icons.Filled.Home, contentDescription = null) },
                                    label = { Text(stringResource(R.string.movies_tab)) },
                                )
                                NavigationBarItem(
                                    selected = onFavoritesTab,
                                    onClick = { navController.switchTab(FavoritesRoute) },
                                    icon = { Icon(Icons.Filled.Favorite, contentDescription = null) },
                                    label = { Text(stringResource(R.string.favorites_title)) },
                                )
                            }
                        }
                    },
                ) { innerPadding ->
                    NavHost(
                        navController,
                        startDestination = MovieListRoute,
                        modifier = Modifier.padding(innerPadding),
                    ) {
                        composable<MovieListRoute> {
                            MovieListScreen(viewModel, onItemClick = ::openItem)
                        }
                        composable<FavoritesRoute> {
                            FavoritesScreen(viewModel, onItemClick = ::openItem)
                        }
                        composable<MovieDetailRoute> { entry ->
                            val route = entry.toRoute<MovieDetailRoute>()
                            viewModel.movieById(route.id)?.let { movie ->
                                MovieDetailScreen(movie, viewModel, onBack = navController::popBackStack)
                            }
                        }
                        composable<TvDetailRoute> { entry ->
                            val route = entry.toRoute<TvDetailRoute>()
                            viewModel.tvShowById(route.id)?.let { show ->
                                TvShowDetailScreen(show, viewModel, onBack = navController::popBackStack)
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun <T : Any> NavHostController.switchTab(route: T) {
    navigate(route) {
        popUpTo(graph.startDestinationId) { saveState = true }
        launchSingleTop = true
        restoreState = true
    }
}
