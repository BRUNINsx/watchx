package com.watchx.app.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.watchx.app.Graph
import com.watchx.app.core.CatalogDef
import com.watchx.app.core.Meta
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.EmptyState
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.PosterCard
import com.watchx.app.ui.PosterSkeleton
import com.watchx.app.ui.Route
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxChip
import com.watchx.app.ui.WxField
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch

private val GENRES = listOf(
    "" to "Todos", "Action" to "Ação", "Comedy" to "Comédia", "Drama" to "Drama", "Animation" to "Animação",
    "Sci-Fi" to "Ficção", "Thriller" to "Suspense", "Horror" to "Terror", "Romance" to "Romance",
    "Adventure" to "Aventura", "Crime" to "Crime", "Fantasy" to "Fantasia", "Family" to "Família",
    "Documentary" to "Documentário", "Mystery" to "Mistério",
)

/** Explore tab state, kept alive between tab switches. */
class ExploreModel(private val app: AppState) {
    var query by mutableStateOf("")
    var type by mutableStateOf("movie")
    var catalog by mutableStateOf<CatalogDef?>(null)
    var genre by mutableStateOf("")
    val items = mutableStateListOf<Meta>()
    var loading by mutableStateOf(false)
    var error by mutableStateOf<String?>(null)
    var end by mutableStateOf(false)
    private var job: Job? = null
    private var gen = 0
    private var started = false

    fun start() { if (!started) { started = true; reload() } }

    fun reload(debounce: Long = 0) {
        job?.cancel()
        gen++
        items.clear(); end = false; error = null; loading = true
        val g = gen
        job = Graph.scope.launch {
            if (debounce > 0) delay(debounce)
            fetch(0, g)
        }
    }

    fun more() {
        if (loading || end || error != null) return
        val g = gen
        loading = true
        job = Graph.scope.launch { fetch(items.size, g) }
    }

    private suspend fun fetch(skip: Int, g: Int) {
        val q = query.trim()
        val c = catalog
        val res = runCatching {
            when {
                q.length >= 2 -> app.stremio.search(app.profile?.addons ?: emptyList(), type, q, skip)
                c != null -> app.stremio.catalog(c.type, addon = c.addonUrl, id = c.id, skip = skip, genre = genre.takeIf { it in c.genreOptions } ?: "")
                else -> app.stremio.catalog(type, skip = skip, genre = genre)
            }
        }
        if (g != gen) return
        res.onSuccess { list ->
            val seen = items.map { it.key }.toHashSet()
            val fresh = list.filter { seen.add(it.key) }
            items.addAll(fresh)
            if (fresh.isEmpty() || (q.length >= 2 && skip == 0 && list.size < 20)) end = true
        }.onFailure { if (items.isEmpty()) error = it.message ?: "Não foi possível carregar." else end = true }
        loading = false
    }
}

@Composable
fun ExploreScreen(app: AppState) {
    val model = app.explore
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    LaunchedEffect(Unit) { model.start() }
    val catalogs = remember(profile.addons, model.type) {
        profile.addons.flatMap { a -> a.catalogs.filter { it.type == model.type && !it.needsExtra && a.url != com.watchx.app.core.CINEMETA } }.take(14)
    }
    val grid = rememberLazyGridState()
    val nearEnd by remember { derivedStateOf { grid.layoutInfo.visibleItemsInfo.lastOrNull()?.index?.let { it >= grid.layoutInfo.totalItemsCount - 8 } == true } }
    LaunchedEffect(grid) {
        snapshotFlow { nearEnd }.distinctUntilChanged().collect { if (it && model.items.isNotEmpty()) model.more() }
    }
    val searching = model.query.trim().length >= 2

    LazyVerticalGrid(
        columns = GridCells.Adaptive(106.dp),
        state = grid,
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 150.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        item(span = { GridItemSpan(maxLineSpan) }) { TopBar(app, inset = 0.dp) }
        item(span = { GridItemSpan(maxLineSpan) }) {
            Column {
                ScreenTitle("CINEMA DE BOLSO", "Explorar", "Filmes e séries de todos os seus complementos.", hPad = 0.dp)
                Spacer(Modifier.height(14.dp))
                WxField(
                    model.query, { model.query = it; model.reload(450) }, "Buscar filmes e séries…", icon = "search",
                    imeAction = ImeAction.Search, onDone = { model.reload() },
                    trailing = if (model.query.isNotEmpty()) ({ IconBtn("close", { model.query = ""; model.reload() }, size = 34.dp, iconSize = 15.dp, bg = Wx.surface) }) else null,
                )
                Spacer(Modifier.height(14.dp))
                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    item { WxChip("Filmes", model.type == "movie", { if (model.type != "movie") { model.type = "movie"; model.catalog = null; model.reload() } }, icon = "film") }
                    item { WxChip("Séries", model.type == "series", { if (model.type != "series") { model.type = "series"; model.catalog = null; model.reload() } }, icon = "tv") }
                    if (!searching) {
                        item { WxChip("Em alta", model.catalog == null, { model.catalog = null; model.reload() }, icon = "spark") }
                        items(catalogs, key = { it.key }) { c ->
                            WxChip(c.name.ifBlank { c.addonName }, model.catalog?.key == c.key, { model.catalog = c; model.genre = ""; model.reload() })
                        }
                    }
                }
                AnimatedVisibility(!searching && (model.catalog == null || model.catalog!!.genreOptions.isNotEmpty()), enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
                    val opts = model.catalog?.genreOptions?.map { it to it }?.let { listOf("" to "Todos") + it } ?: GENRES
                    LazyRow(Modifier.padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        items(opts, key = { it.first }) { (g, label) ->
                            WxChip(label, model.genre == g, { model.genre = g; model.reload() })
                        }
                    }
                }
                Spacer(Modifier.height(8.dp))
            }
        }
        when {
            model.error != null && model.items.isEmpty() -> item(span = { GridItemSpan(maxLineSpan) }) {
                EmptyState("info", "Não deu para carregar", model.error ?: "", action = { WxButton("Tentar de novo", { model.reload() }, style = BtnStyle.Secondary, icon = "refresh") })
            }
            model.items.isEmpty() && model.loading -> items(9) { PosterSkeleton(width = 200.dp) }
            model.items.isEmpty() -> item(span = { GridItemSpan(maxLineSpan) }) {
                EmptyState(
                    "search", "Nada por aqui", if (searching) "Tente outro nome ou instale mais complementos." else "Esse catálogo está vazio.",
                    action = { WxButton("Complementos", { app.navigate(Route.Addons) }, style = BtnStyle.Secondary, icon = "puzzle") },
                )
            }
            else -> {
                items(model.items, key = { it.key }) { m ->
                    PosterCard(
                        m, onClick = { app.openDetails(m, "explore:${m.key}") }, modifier = Modifier.fillMaxWidth().animateItem(),
                        width = 200.dp, favorite = profile.isFavorite(m), onFavorite = { app.store.favorite(m) }, sharedKey = "explore:${m.key}",
                    )
                }
                if (model.loading) item(span = { GridItemSpan(maxLineSpan) }) {
                    Box(Modifier.fillMaxWidth().padding(16.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(Modifier.size(26.dp), color = Wx.lavender, strokeWidth = 2.5.dp)
                    }
                }
            }
        }
    }
}

