package com.watchx.app.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.core.HistoryEntry
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.core.StreamInfo
import com.watchx.app.core.StreamResult
import com.watchx.app.core.Video
import com.watchx.app.core.jsonOf
import com.watchx.app.core.withSubtitles
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.Divider
import com.watchx.app.ui.EmptyState
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.Img
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tag
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxChip
import com.watchx.app.ui.WxField
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.WxSheet
import com.watchx.app.ui.pressable
import com.watchx.app.ui.sharedPoster
import com.watchx.app.ui.shimmer
import com.watchx.app.ui.theme.Wx
import kotlinx.serialization.json.JsonObject

@Composable
fun DetailsScreen(app: AppState, initial: Meta, sharedKey: String?) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    val room by app.roomState.collectAsState()
    var meta by remember(initial.key) { mutableStateOf(initial) }
    var loadingMeta by remember(initial.key) { mutableStateOf(true) }
    LaunchedEffect(initial.key) {
        runCatching { app.stremio.meta(initial, profile.addons) }.onSuccess { meta = it }
        loadingMeta = false
    }
    var sources by remember { mutableStateOf<SourceRequest?>(null) }
    val list = rememberLazyListState()
    val scrolled by remember { derivedStateOf { list.firstVisibleItemIndex > 0 || list.firstVisibleItemScrollOffset > 700 } }
    val fav = profile.isFavorite(meta)

    // What "Continuar" means for this title.
    val lastEntry: HistoryEntry? = remember(profile.history, meta.key) {
        profile.history.filter { it.parsed?.media?.let { m -> m.id == meta.id && m.type == meta.type } == true }.maxByOrNull { it.at }
    }
    val episodes = remember(meta.videos) { meta.videos.sortedWith(compareBy({ if (it.season == 0) 9999 else it.season }, { it.episode })) }
    val nextAfterLast: Video? = remember(lastEntry, episodes) {
        val last = lastEntry?.parsed ?: return@remember null
        if (!lastEntry.finished) return@remember null
        val i = episodes.indexOfFirst { it.id == last.videoId }
        if (i >= 0) episodes.getOrNull(i + 1) else null
    }

    val seasons = remember(episodes) { episodes.map { it.season }.distinct() }
    var season by remember(meta.key, seasons) {
        mutableStateOf(
            lastEntry?.parsed?.videoId?.let { v -> episodes.firstOrNull { it.id == v }?.season }
                ?: seasons.firstOrNull { it > 0 } ?: seasons.firstOrNull() ?: 0
        )
    }

    Box(Modifier.fillMaxSize().background(Wx.bg)) {
        LazyColumn(state = list, modifier = Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 60.dp)) {
            item(key = "hero") {
                Box(Modifier.fillMaxWidth().height(440.dp).clipToBounds()) {
                    Img(
                        meta.artUrls,
                        Modifier.fillMaxSize().graphicsLayer {
                            val off = if (list.firstVisibleItemIndex == 0) list.firstVisibleItemScrollOffset.toFloat() else 0f
                            translationY = off * 0.5f
                            val s = 1.08f + off / 4000f
                            scaleX = s; scaleY = s
                        },
                    )
                    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0f to Color(0x990D0C10), 0.3f to Color(0x220D0C10), 0.72f to Color(0xCC0D0C10), 1f to Wx.bg)))
                    Row(Modifier.align(Alignment.BottomStart).padding(horizontal = 20.dp), verticalAlignment = Alignment.Bottom) {
                        Img(
                            meta.posterUrls,
                            Modifier.width(112.dp).aspectRatio(2f / 3f).sharedPoster(sharedKey).clip(RoundedCornerShape(18.dp)).border(1.dp, Color(0x33FFFFFF), RoundedCornerShape(18.dp)),
                        )
                        Spacer(Modifier.width(16.dp))
                        Column(Modifier.weight(1f).padding(bottom = 4.dp)) {
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Pill(meta.typeLabel.uppercase(), Wx.lavender)
                                if (meta.imdbRating.isNotEmpty()) Pill("★ ${meta.imdbRating}", Wx.gold)
                            }
                            Spacer(Modifier.height(10.dp))
                            Text(meta.name, style = MaterialTheme.typography.headlineLarge.copy(fontSize = 28.sp, lineHeight = 31.sp), maxLines = 3, overflow = TextOverflow.Ellipsis)
                            Spacer(Modifier.height(6.dp))
                            Text(
                                listOfNotNull(meta.releaseInfo.ifEmpty { null }, meta.runtime.ifEmpty { null }, if (meta.isSeries && seasons.isNotEmpty()) "${seasons.count { it > 0 }} temporadas" else null).joinToString("  ·  "),
                                style = MaterialTheme.typography.bodyMedium, color = Wx.muted,
                            )
                        }
                    }
                }
            }
            item(key = "actions") {
                Column(Modifier.padding(horizontal = 20.dp, vertical = 18.dp)) {
                    val resume = lastEntry?.takeIf { !it.finished }?.parsed
                    val mainLabel = when {
                        resume != null && meta.isSeries -> "Continuar ${episodeLabel(resume.videoId) ?: ""}".trim()
                        resume != null -> "Continuar de ${fmtTime(lastEntry.position.toLong())}"
                        nextAfterLast != null -> "Assistir ${nextAfterLast.label}"
                        room.active && !room.isHost -> "Sugerir para a sala"
                        else -> "Assistir"
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        WxButton(mainLabel, {
                            when {
                                resume != null -> app.play(resume, lastEntry.position.toLong(), meta)
                                nextAfterLast != null -> sources = SourceRequest(nextAfterLast.id, nextAfterLast.label, false)
                                meta.isSeries -> episodes.firstOrNull { it.season > 0 }?.let { sources = SourceRequest(it.id, it.label, false) } ?: run { sources = SourceRequest(null, "", false) }
                                else -> sources = SourceRequest(null, "", false)
                            }
                        }, icon = "play", modifier = Modifier.weight(1f))
                        Spacer(Modifier.width(10.dp))
                        IconBtn(if (fav) "check" else "plus", { app.store.favorite(meta); app.toast(if (fav) "Removido da sua lista." else "Salvo na sua lista.", ToastKind.Success) }, size = 50.dp, tint = if (fav) Wx.mint else Wx.text)
                    }
                    if (resume != null && !resume.media.isYoutube && (!room.active || room.isHost)) {
                        // The resume button replays the last source; this is the way out when that source is bad.
                        val st = resume.stream
                        Spacer(Modifier.height(10.dp))
                        Row(
                            Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Wx.surface).border(1.dp, Wx.lineSoft, RoundedCornerShape(16.dp))
                                .pressable({ sources = SourceRequest(resume.videoId, episodeLabel(resume.videoId) ?: "", false) }, scaleDown = 0.98f)
                                .padding(horizontal = 14.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            WxIcon("layers", size = 17.dp, tint = Wx.lavender)
                            Spacer(Modifier.width(10.dp))
                            Column(Modifier.weight(1f)) {
                                Text("FONTE ATUAL", fontSize = 9.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.2.sp, color = Wx.faint)
                                Text(
                                    listOfNotNull(st.quality.ifEmpty { null }, st.addonName.ifEmpty { null } ?: st.headline).joinToString("  ·  "),
                                    style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis,
                                )
                            }
                            Text("Trocar", color = Wx.lavender, fontWeight = FontWeight.W800, fontSize = 13.sp)
                        }
                    }
                    if (!room.active || room.isHost) {
                        Spacer(Modifier.height(10.dp))
                        WxButton(
                            if (room.active) "Passar na sala ${room.name}" else "Assistir junto com a turma",
                            {
                                val ep = if (meta.isSeries) (resume?.videoId ?: nextAfterLast?.id ?: episodes.firstOrNull { it.season > 0 }?.id) else null
                                if (resume != null && !meta.isSeries) app.playTogether(resume)
                                else sources = SourceRequest(ep, ep?.let { episodeLabel(it) } ?: "", true)
                            },
                            icon = "users", style = BtnStyle.Secondary, modifier = Modifier.fillMaxWidth(),
                        )
                    }
                    if (meta.description.isNotEmpty() || loadingMeta) {
                        Spacer(Modifier.height(20.dp))
                        if (meta.description.isEmpty()) {
                            Box(Modifier.fillMaxWidth().height(14.dp).shimmer(RoundedCornerShape(7.dp)))
                            Spacer(Modifier.height(8.dp))
                            Box(Modifier.fillMaxWidth(0.7f).height(14.dp).shimmer(RoundedCornerShape(7.dp)))
                        } else {
                            var expanded by remember { mutableStateOf(false) }
                            Text(
                                meta.description, style = MaterialTheme.typography.bodyLarge, color = Color(0xFFD6D3E2),
                                maxLines = if (expanded) Int.MAX_VALUE else 4, overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.animateContentSize(tween(320, easing = FastOutSlowInEasing)).pressable({ expanded = !expanded }, scaleDown = 1f),
                            )
                        }
                    }
                    if (meta.genres.isNotEmpty()) {
                        Spacer(Modifier.height(16.dp))
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            meta.genres.take(6).forEach { Tag(it, Wx.muted) }
                        }
                    }
                    if (meta.cast.isNotEmpty()) {
                        Spacer(Modifier.height(14.dp))
                        Text("Elenco  ", style = MaterialTheme.typography.labelMedium, color = Wx.faint)
                        Text(meta.cast.take(6).joinToString(", "), style = MaterialTheme.typography.bodyMedium, color = Wx.muted)
                    }
                }
            }
            if (meta.isSeries) {
                item(key = "season-head") {
                    Column {
                        Divider(Modifier.padding(horizontal = 20.dp))
                        Spacer(Modifier.height(18.dp))
                        Text("Episódios", style = MaterialTheme.typography.headlineSmall, modifier = Modifier.padding(horizontal = 20.dp))
                        Spacer(Modifier.height(12.dp))
                        if (seasons.size > 1) {
                            LazyRow(contentPadding = PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                items(seasons) { s -> WxChip(if (s == 0) "Extras" else "Temporada $s", s == season, { season = s }) }
                            }
                            Spacer(Modifier.height(6.dp))
                        }
                    }
                }
                if (loadingMeta && episodes.isEmpty()) {
                    items(4) {
                        Row(Modifier.padding(horizontal = 20.dp, vertical = 8.dp)) {
                            Box(Modifier.width(132.dp).aspectRatio(16f / 9f).shimmer(RoundedCornerShape(14.dp)))
                            Spacer(Modifier.width(14.dp))
                            Column(Modifier.weight(1f)) {
                                Box(Modifier.fillMaxWidth(0.8f).height(14.dp).shimmer(RoundedCornerShape(7.dp)))
                                Spacer(Modifier.height(8.dp))
                                Box(Modifier.fillMaxWidth(0.5f).height(12.dp).shimmer(RoundedCornerShape(6.dp)))
                            }
                        }
                    }
                } else if (episodes.isEmpty()) {
                    item { EmptyState("tv", "Sem episódios", "Esse complemento não listou os episódios.") }
                } else {
                    val shown = episodes.filter { it.season == season }
                    items(shown, key = { "ep:" + it.id }) { ep ->
                        val h = profile.progressFor(ep.id, meta.type)
                        EpisodeRow(ep, meta, h, Modifier.animateItem()) { sources = SourceRequest(ep.id, ep.label, false) }
                    }
                }
            }
        }

        // Floating top bar that turns solid on scroll.
        Box(Modifier.fillMaxWidth()) {
            AnimatedVisibility(scrolled, enter = fadeIn(), exit = fadeOut()) {
                Box(Modifier.fillMaxWidth().background(Color(0xF00D0C10)).statusBarsPadding().height(62.dp))
            }
            Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 14.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconBtn("back", { app.back() }, bg = Color(0x660D0C10), border = Color(0x26FFFFFF))
                Spacer(Modifier.width(12.dp))
                AnimatedVisibility(scrolled, Modifier.weight(1f), enter = fadeIn() + slideInVertically { it / 2 }, exit = fadeOut()) {
                    Text(meta.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (!scrolled) Spacer(Modifier.weight(1f))
                IconBtn("heart", { app.store.favorite(meta) }, bg = Color(0x660D0C10), border = Color(0x26FFFFFF), tint = if (fav) Wx.pink else Wx.text)
            }
        }
    }

    sources?.let { req ->
        SourcesSheet(app, meta, req) { sources = null }
    }
}

@Composable
private fun EpisodeRow(ep: Video, meta: Meta, h: HistoryEntry?, modifier: Modifier, onClick: () -> Unit) {
    Row(modifier.fillMaxWidth().pressable(onClick, scaleDown = 0.98f).padding(horizontal = 20.dp, vertical = 9.dp)) {
        Box(Modifier.width(132.dp).aspectRatio(16f / 9f).clip(RoundedCornerShape(14.dp)).border(1.dp, Wx.lineSoft, RoundedCornerShape(14.dp))) {
            Img(listOf(ep.thumbnail) + meta.artUrls, Modifier.fillMaxSize())
            Box(Modifier.fillMaxSize().background(Color(0x330D0C10)))
            Box(Modifier.align(Alignment.Center).size(32.dp).clip(CircleShape).background(Color(0x66000000)), contentAlignment = Alignment.Center) {
                WxIcon(if (h?.finished == true) "check" else "play", size = 14.dp, tint = if (h?.finished == true) Wx.mint else Color.White)
            }
            if (h != null && !h.finished && h.fraction > 0.01f) {
                Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(3.dp).background(Color(0x55FFFFFF))) {
                    Box(Modifier.fillMaxWidth(h.fraction).height(3.dp).background(Wx.lavender))
                }
            }
        }
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text("E${ep.episode}  ·  ${ep.title.ifBlank { "Episódio ${ep.episode}" }}", style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
            if (ep.released.length >= 10) {
                Spacer(Modifier.height(3.dp))
                Text(ep.released.take(10).split("-").reversed().joinToString("/"), style = MaterialTheme.typography.bodySmall, color = Wx.faint)
            }
            if (ep.overview.isNotBlank()) {
                Spacer(Modifier.height(4.dp))
                Text(ep.overview, style = MaterialTheme.typography.bodySmall, color = Wx.muted, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}
