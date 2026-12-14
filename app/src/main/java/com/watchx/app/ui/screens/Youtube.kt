package com.watchx.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.watchx.app.Graph
import com.watchx.app.core.Selection
import com.watchx.app.core.getJson
import com.watchx.app.core.s
import com.watchx.app.core.o
import com.watchx.app.core.a
import com.watchx.app.core.obj
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.Card
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.Img
import com.watchx.app.ui.Route
import com.watchx.app.ui.SectionHeader
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxField
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.pressable
import com.watchx.app.ui.shimmer
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import java.net.URLEncoder

data class YtItem(val id: String, val title: String, val channel: String = "", val thumb: String = "https://i.ytimg.com/vi/$id/hqdefault.jpg")

fun youtubeId(input: String): String? {
    val t = input.trim()
    if (Regex("^[A-Za-z0-9_-]{11}$").matches(t)) return t
    val patterns = listOf(
        Regex("youtu\\.be/([A-Za-z0-9_-]{11})"),
        Regex("[?&]v=([A-Za-z0-9_-]{11})"),
        Regex("/(?:shorts|embed|live|v)/([A-Za-z0-9_-]{11})"),
    )
    return patterns.firstNotNullOfOrNull { it.find(t)?.groupValues?.get(1) }
}

class YoutubeModel(private val app: AppState) {
    var query by mutableStateOf("")
    val results = mutableStateListOf<YtItem>()
    var loading by mutableStateOf(false)
    var message by mutableStateOf<String?>(null)
    private var job: Job? = null

    private fun enc(s: String) = URLEncoder.encode(s, "UTF-8")

    fun submit(together: Boolean = false) {
        val q = query.trim()
        if (q.isEmpty()) return
        val id = youtubeId(q)
        job?.cancel()
        if (id != null) {
            loading = true
            job = Graph.scope.launch {
                val title = runCatching {
                    Graph.http.getJson("https://www.youtube.com/oembed?format=json&url=" + enc("https://www.youtube.com/watch?v=$id")).s("title")
                }.getOrNull() ?: "Vídeo do YouTube"
                loading = false
                query = ""
                val sel = Selection.youtube(id, title)
                if (together) app.playTogether(sel) else app.play(sel, 0)
            }
            return
        }
        val key = app.profile?.settings?.youtubeKey?.trim().orEmpty()
        if (key.isEmpty()) {
            message = "Para buscar por nome, adicione uma chave da API do YouTube nas configurações. Colar links funciona sempre."
            return
        }
        loading = true
        message = null
        job = Graph.scope.launch {
            runCatching {
                val r = Graph.http.getJson("https://www.googleapis.com/youtube/v3/search?part=snippet&type=video&maxResults=24&q=${enc(q)}&key=${enc(key)}")
                r.a("items")?.mapNotNull { e ->
                    val o = e.obj() ?: return@mapNotNull null
                    val vid = o.o("id")?.s("videoId") ?: return@mapNotNull null
                    val sn = o.o("snippet")
                    YtItem(
                        vid, android.text.Html.fromHtml(sn?.s("title") ?: "", 0).toString(), sn?.s("channelTitle") ?: "",
                        sn?.o("thumbnails")?.o("high")?.s("url") ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg",
                    )
                } ?: emptyList()
            }.onSuccess { results.clear(); results.addAll(it); if (it.isEmpty()) message = "Nenhum vídeo encontrado." }
                .onFailure { message = "A busca falhou: ${it.message}" }
            loading = false
        }
    }
}

@Composable
fun YoutubeScreen(app: AppState) {
    val m = app.youtube
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    val recent = profile.history.mapNotNull { it.parsed }.filter { it.media.isYoutube || it.source.s("ytId") != null }.distinctBy { it.key }.take(8)
    val room by app.roomState.collectAsState()

    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 150.dp)) {
        item { TopBar(app) }
        item { ScreenTitle("YOUTUBE JUNTO", "Cole e dê o play", "Clipes, trailers, lives e vídeos longos, sincronizados com a sala.") }
        item {
            Column(Modifier.padding(horizontal = 20.dp, vertical = 8.dp)) {
                WxField(
                    m.query, { m.query = it; m.message = null }, "Link do YouTube ou busca…", icon = "youtube",
                    imeAction = ImeAction.Go, onDone = { m.submit() },
                    trailing = { IconBtn("arrow", { m.submit() }, size = 38.dp, iconSize = 17.dp, bg = Wx.primary, tint = Wx.onPrimary, border = Color.Transparent) },
                )
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    WxButton("Assistir", { m.submit() }, icon = "play", modifier = Modifier.weight(1f), loading = m.loading, small = true)
                    if (!room.active || room.isHost) WxButton("Com a turma", { m.submit(together = true) }, icon = "users", modifier = Modifier.weight(1f), style = BtnStyle.Secondary, small = true)
                }
                m.message?.let { msg ->
                    Spacer(Modifier.height(12.dp))
                    Card(padding = 14.dp, bg = Wx.plum, border = Wx.plumLine) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            WxIcon("info", size = 18.dp, tint = Wx.lavender)
                            Spacer(Modifier.width(10.dp))
                            Text(msg, style = MaterialTheme.typography.bodyMedium, color = Color(0xFFEADBF8), modifier = Modifier.weight(1f))
                        }
                        if (msg.contains("chave")) {
                            Spacer(Modifier.height(10.dp))
                            WxButton("Abrir configurações", { app.navigate(Route.Settings) }, style = BtnStyle.Ghost, small = true, icon = "settings")
                        }
                    }
                }
            }
        }
        if (m.loading && m.results.isEmpty()) items(3) {
            Box(Modifier.padding(horizontal = 20.dp, vertical = 8.dp).fillMaxWidth().aspectRatio(16f / 9f).shimmer(RoundedCornerShape(22.dp)))
        }
        if (m.results.isNotEmpty()) {
            item { Spacer(Modifier.height(16.dp)); SectionHeader("Resultados", "BUSCA") }
            items(m.results, key = { "r" + it.id }) { v -> YtCard(v, Modifier.animateItem()) { app.play(Selection.youtube(v.id, v.title), 0) } }
        }
        if (recent.isNotEmpty()) {
            item { Spacer(Modifier.height(20.dp)); SectionHeader("Vistos recentemente", "SEU HISTÓRICO") }
            items(recent, key = { "h" + it.key }) { s ->
                val id = s.source.s("ytId") ?: s.media.id
                YtCard(YtItem(id, s.media.name), Modifier.animateItem()) { app.play(s) }
            }
        }
        item { Spacer(Modifier.height(20.dp)); SectionHeader("Para testar agora", "ABERTOS") }
        items(com.watchx.app.ui.OPEN_YOUTUBE, key = { "o" + it.key }) { s ->
            val id = s.source.s("ytId") ?: s.media.id
            YtCard(YtItem(id, s.media.name, "Blender Foundation")) { app.play(s) }
        }
    }
}

@Composable
private fun YtCard(v: YtItem, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(modifier.padding(horizontal = 20.dp, vertical = 8.dp).fillMaxWidth().pressable(onClick, scaleDown = 0.97f)) {
        Box(Modifier.fillMaxWidth().aspectRatio(16f / 9f).clip(RoundedCornerShape(22.dp)).border(1.dp, Wx.lineSoft, RoundedCornerShape(22.dp))) {
            Img(v.thumb, Modifier.fillMaxSize(), fallbackIcon = "youtube")
            Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color.Transparent, Color(0x990D0C10)))))
            Box(Modifier.align(Alignment.Center).size(54.dp).clip(CircleShape).background(Color(0xE6FFFFFF)), contentAlignment = Alignment.Center) {
                WxIcon("play", size = 20.dp, tint = Wx.onPrimary)
            }
        }
        Spacer(Modifier.height(10.dp))
        Text(v.title, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
        if (v.channel.isNotEmpty()) Text(v.channel, style = MaterialTheme.typography.bodySmall, color = Wx.muted, maxLines = 1)
    }
}

@Suppress("unused")
private fun toastBadLink(app: AppState) = app.toast("Esse link não parece ser do YouTube.", ToastKind.Error)
