package com.watchx.app.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.core.StreamInfo
import com.watchx.app.core.StreamResult
import com.watchx.app.core.jsonOf
import com.watchx.app.core.withSubtitles
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.EmptyState
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tag
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxChip
import com.watchx.app.ui.WxField
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.WxSheet
import com.watchx.app.ui.pressable
import com.watchx.app.ui.shimmer
import com.watchx.app.ui.theme.Wx
import kotlinx.serialization.json.JsonObject

enum class SourceFilter(val label: String) { All("Todas"), Dub("Dublado · PT-BR"), Direct("Sem torrent"), Uhd("4K"), Fhd("1080p"), Hd("720p") }

/**
 * Which video to list sources for. [switching] = opened from the player: picking a source swaps it in place and keeps
 * the current position.
 */
data class SourceRequest(
    val videoId: String?,
    val label: String,
    val together: Boolean,
    val switching: Boolean = false,
    val filter: SourceFilter = SourceFilter.All,
)

private fun SourceFilter.matches(s: StreamInfo) = when (this) {
    SourceFilter.All -> true
    SourceFilter.Dub -> "PT-BR" in s.tags
    SourceFilter.Direct -> !s.isTorrent && s.playable
    SourceFilter.Uhd -> s.quality == "4K"
    SourceFilter.Fhd -> s.quality == "1080p"
    SourceFilter.Hd -> s.quality == "720p"
}

/** Same stream as the one playing (addons return fresh objects each time, so compare what identifies the video). */
fun sameStream(a: StreamInfo, b: StreamInfo?): Boolean {
    if (b == null) return false
    if (a.url != null && a.url == b.url) return true
    return a.infoHash != null && a.infoHash == b.infoHash && (a.fileIdx ?: -1) == (b.fileIdx ?: -1)
}

@Composable
fun SourcesSheet(app: AppState, meta: Meta, req: SourceRequest, onDismiss: () -> Unit) {
    val profile = app.profile ?: return
    val ctx = LocalContext.current
    val current = if (req.switching) app.player.ui.value.selection?.stream else null
    var result by remember(req) { mutableStateOf<StreamResult?>(null) }
    var failure by remember(req) { mutableStateOf<String?>(null) }
    var filter by remember(req) { mutableStateOf(req.filter) }
    var showLink by remember { mutableStateOf(false) }
    var link by remember { mutableStateOf("") }
    LaunchedEffect(req) {
        runCatching { app.debugStreams ?: app.stremio.streams(meta, req.videoId, profile.addons) }
            .onSuccess { result = it }.onFailure { failure = it.message ?: "Erro ao buscar fontes." }
    }

    fun pick(raw: JsonObject) {
        val st = StreamInfo(raw)
        if (!st.playable) {
            st.externalUrl?.let { runCatching { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(it))) } }
            return
        }
        if (sameStream(st, current)) { onDismiss(); return }
        val res = result
        val src = if (res != null) withSubtitles(raw, res.subtitles) else raw
        val sel = Selection(meta, src, app.stremio.streamVideoId(meta, req.videoId, raw))
        onDismiss()
        when {
            req.switching -> app.switchSource(sel, meta)
            req.together -> app.playTogether(sel)
            else -> app.play(sel, null, meta)
        }
    }

    val title = when {
        req.switching -> "Trocar fonte"
        req.label.isNotEmpty() -> "Fontes · ${req.label}"
        else -> "Escolha a fonte"
    }
    WxSheet(title, onDismiss) {
        Text(
            when {
                req.switching -> "Continua do mesmo ponto. Travou ou está lenta? Prefira outra qualidade, uma fonte direta ou com mais seeds."
                req.together -> "A sala abre com a fonte escolhida e todo mundo assiste junto."
                else -> "Ordenadas por qualidade. Torrents tocam direto no app."
            },
            style = MaterialTheme.typography.bodyMedium, color = Wx.muted,
        )
        Spacer(Modifier.height(12.dp))
        val res = result
        AnimatedContent(
            targetState = when { failure != null -> 2; res == null -> 0; else -> 1 },
            transitionSpec = { fadeIn(tween(260)) togetherWith fadeOut(tween(160)) },
            label = "sources",
        ) { state ->
            when (state) {
                0 -> Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        com.watchx.app.ui.LiveDot(Wx.lavender)
                        Spacer(Modifier.width(8.dp))
                        Text("Consultando seus complementos…", style = MaterialTheme.typography.bodyMedium, color = Wx.muted)
                    }
                    repeat(4) { Box(Modifier.fillMaxWidth().height(74.dp).shimmer(RoundedCornerShape(18.dp))) }
                }
                2 -> EmptyState("info", "Não deu para buscar fontes", failure ?: "", action = {
                    WxButton("Complementos", { onDismiss(); app.navigate(Route.Addons) }, style = BtnStyle.Secondary, icon = "puzzle")
                })
                else -> {
                    // Read the state, not the captured value: while animating out, an old result can be gone.
                    val res = result ?: return@AnimatedContent
                    val all = res.sources.map { StreamInfo(it) }
                    if (all.isEmpty()) {
                        EmptyState(
                            "puzzle", "Nenhuma fonte encontrada",
                            if (res.consulted.isEmpty()) "Nenhum complemento instalado oferece fontes para este título. Instale um complemento de streams."
                            else "Consultamos ${res.consulted.joinToString()}. Tente outro complemento ou um link direto.",
                            action = { WxButton("Instalar complementos", { onDismiss(); app.navigate(Route.Addons) }, icon = "plus") },
                        )
                    } else {
                        val shown = all.filter { filter.matches(it) }
                            .sortedWith(compareByDescending<StreamInfo> { it.playable }.thenByDescending { it.qualityRank }.thenByDescending { it.seeders ?: 0 })
                        val best = all.filter { it.playable && it.quality != "CAM" && !sameStream(it, current) }
                            .maxWithOrNull(compareBy<StreamInfo> { if (it.isTorrent) (it.seeders ?: 0).coerceAtMost(40) / 10 else 4 }.thenBy { it.qualityRank.coerceAtMost(3) })
                        LazyColumn(Modifier.fillMaxWidth().heightIn(max = 560.dp).testTag("sources-list"), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            item {
                                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    items(SourceFilter.entries.filter { f -> f == SourceFilter.All || f == filter || all.any { f.matches(it) } }) { f ->
                                        WxChip(f.label, filter == f, { filter = f })
                                    }
                                }
                            }
                            if (best != null && filter == SourceFilter.All) item {
                                Column(
                                    Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp))
                                        .background(Brush.linearGradient(listOf(Color(0xFF2B2140), Color(0xFF1D1729))))
                                        .border(1.dp, Color(0x559C74FF), RoundedCornerShape(22.dp)).padding(16.dp)
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        WxIcon("spark", size = 15.dp, tint = Wx.gold)
                                        Spacer(Modifier.width(6.dp))
                                        Text(if (req.switching) "MELHOR ALTERNATIVA" else "ESCOLHA RÁPIDA", fontSize = 10.sp, fontWeight = FontWeight.W800, letterSpacing = 1.4.sp, color = Wx.gold)
                                    }
                                    Spacer(Modifier.height(8.dp))
                                    Text(best.headline, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    Text(listOfNotNull(best.quality.ifEmpty { null }, best.addonName, best.sizeText).joinToString("  ·  "), style = MaterialTheme.typography.bodySmall, color = Wx.muted)
                                    Spacer(Modifier.height(12.dp))
                                    WxButton(
                                        when { req.switching -> "Trocar para essa"; req.together -> "Abrir sala com essa"; else -> "Tocar agora" },
                                        { pick(best.raw) }, icon = "play", modifier = Modifier.fillMaxWidth(), small = true,
                                    )
                                }
                            }
                            if (shown.isEmpty()) item {
                                Text("Nenhuma fonte com esse filtro.", style = MaterialTheme.typography.bodyMedium, color = Wx.muted, modifier = Modifier.padding(vertical = 10.dp))
                            }
                            items(shown.size) { i -> SourceRow(shown[i], sameStream(shown[i], current)) { pick(shown[i].raw) } }
                            if (res.errors.isNotEmpty()) item {
                                Text("${res.errors.size} complemento(s) não responderam.", style = MaterialTheme.typography.bodySmall, color = Wx.faint, modifier = Modifier.padding(vertical = 6.dp))
                            }
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height(12.dp))
        if (!showLink) {
            WxButton("Tenho um link direto", { showLink = true }, style = BtnStyle.Ghost, icon = "link", small = true)
        } else {
            WxField(link, { link = it }, "https://…/video.mp4 ou .m3u8", icon = "link", keyboard = androidx.compose.ui.text.input.KeyboardType.Uri, onDone = {
                if (link.startsWith("http")) pick(jsonOf("name" to "Link direto", "title" to "Link direto", "url" to link.trim()))
            })
            Spacer(Modifier.height(8.dp))
            WxButton("Tocar link", {
                if (link.startsWith("http")) pick(jsonOf("name" to "Link direto", "title" to "Link direto", "url" to link.trim()))
                else app.toast("Cole um link HTTP ou HTTPS.", ToastKind.Error)
            }, style = BtnStyle.Secondary, icon = "play", modifier = Modifier.fillMaxWidth())
        }
    }
}

@Composable
private fun SourceRow(s: StreamInfo, playing: Boolean, onClick: () -> Unit) {
    val qColor = when (s.quality) { "4K" -> Wx.gold; "1080p" -> Wx.lavender; "720p" -> Wx.mint; "CAM" -> Wx.danger; else -> Wx.muted }
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))
            .background(if (playing) Wx.lavender.copy(alpha = 0.12f) else Wx.surface)
            .border(1.dp, if (playing) Wx.lavender.copy(alpha = 0.55f) else Wx.lineSoft, RoundedCornerShape(18.dp))
            .pressable(onClick, scaleDown = 0.98f).padding(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.width(54.dp).height(42.dp).clip(RoundedCornerShape(12.dp)).background(qColor.copy(alpha = 0.13f)).border(1.dp, qColor.copy(alpha = 0.3f), RoundedCornerShape(12.dp)),
            contentAlignment = Alignment.Center,
        ) {
            if (s.quality.isNotEmpty()) Text(s.quality, color = qColor, fontWeight = FontWeight.W800, fontSize = 12.sp)
            else WxIcon(if (s.isTorrent) "magnet" else if (s.playable) "play" else "globe", size = 17.dp, tint = qColor)
        }
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(s.headline, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Spacer(Modifier.height(3.dp))
            Text(
                listOfNotNull(s.addonName.ifEmpty { null }, s.sizeText, s.seeders?.let { "$it seeds" }, if (!s.playable) "abre fora do app" else null).joinToString("  ·  "),
                style = MaterialTheme.typography.bodySmall, color = Wx.muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            if (s.tags.isNotEmpty() || playing) {
                Spacer(Modifier.height(6.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    if (playing) Tag("Tocando agora", Wx.lavender)
                    s.tags.take(4).forEach { Tag(it, if (it == "PT-BR") Wx.mint else Wx.lavender) }
                }
            }
        }
        Spacer(Modifier.width(8.dp))
        WxIcon(if (playing) "check" else if (s.isTorrent) "magnet" else "play", size = 16.dp, tint = if (playing) Wx.lavender else Wx.faint)
    }
}
