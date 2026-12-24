package com.watchx.app.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.watchx.app.core.Meta
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.EmptyState
import com.watchx.app.ui.PosterCard
import com.watchx.app.ui.Tab
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxChip

@Composable
fun LibraryScreen(app: AppState) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    var section by rememberSaveable { mutableIntStateOf(if (profile.continueWatching.isNotEmpty()) 0 else 1) }

    val continueItems = profile.continueWatching.mapNotNull { h -> h.parsed?.let { it to h } }
    val finished = profile.finished.mapNotNull { h -> h.parsed?.media }.distinctBy { it.key }

    LazyVerticalGrid(
        columns = GridCells.Adaptive(106.dp),
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 150.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        item(span = { GridItemSpan(maxLineSpan) }) { TopBar(app, inset = 0.dp) }
        item(span = { GridItemSpan(maxLineSpan) }) {
            Column {
                ScreenTitle("SUA ESTANTE", "Minha lista", "Tudo o que você salvou e o que ficou pela metade.", hPad = 0.dp)
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    WxChip("Continuar · ${continueItems.size}", section == 0, { section = 0 }, icon = "clock")
                    WxChip("Salvos · ${profile.favorites.size}", section == 1, { section = 1 }, icon = "heart")
                    WxChip("Vistos", section == 2, { section = 2 }, icon = "check")
                }
                Spacer(Modifier.height(6.dp))
            }
        }
        when (section) {
            0 -> if (continueItems.isEmpty()) item(span = { GridItemSpan(maxLineSpan) }) {
                EmptyState("clock", "Nada pela metade", "Quando você pausar um filme ou série, ele aparece aqui para continuar de onde parou.",
                    action = { WxButton("Explorar", { app.goTab(Tab.Explore) }, icon = "film", style = BtnStyle.Secondary) })
            } else {
                items(continueItems, key = { "c:" + it.first.videoId + it.first.media.type }) { (sel, h) ->
                    PosterCard(
                        sel.media, onClick = { app.play(sel, h.position.toLong(), null) },
                        modifier = Modifier.fillMaxWidth().animateItem(), width = 200.dp, progress = h.fraction.coerceAtLeast(0.03f),
                        onFavorite = { app.store.removeHistory(sel.videoId) }, favorite = false,
                    )
                }
                item(span = { GridItemSpan(maxLineSpan) }) {
                    WxButton("Limpar histórico", { app.store.clearHistory() }, style = BtnStyle.Ghost, icon = "trash", small = true)
                }
            }
            1 -> if (profile.favorites.isEmpty()) item(span = { GridItemSpan(maxLineSpan) }) {
                EmptyState("heart", "Sua lista está vazia", "Toque no coração de um filme ou série para guardar aqui.",
                    action = { WxButton("Descobrir títulos", { app.goTab(Tab.Explore) }, icon = "search", style = BtnStyle.Secondary) })
            } else {
                items(profile.favorites.reversed(), key = { "f:" + it.key }) { m: Meta ->
                    PosterCard(
                        m, onClick = { app.openDetails(m, "lib:${m.key}") }, modifier = Modifier.fillMaxWidth().animateItem(), width = 200.dp,
                        favorite = true, onFavorite = { app.store.favorite(m) }, sharedKey = "lib:${m.key}",
                    )
                }
            }
            else -> if (finished.isEmpty()) item(span = { GridItemSpan(maxLineSpan) }) {
                EmptyState("check", "Nada concluído ainda", "Os títulos que você terminar ficam guardados aqui.")
            } else {
                items(finished, key = { "d:" + it.key }) { m ->
                    PosterCard(m, onClick = { app.openDetails(m, "done:${m.key}") }, modifier = Modifier.fillMaxWidth().animateItem(), width = 200.dp, sharedKey = "done:${m.key}")
                }
            }
        }
    }
}
