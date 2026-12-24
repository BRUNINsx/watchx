package com.watchx.app.ui.screens

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.util.lerp
import com.watchx.app.core.HistoryEntry
import com.watchx.app.core.Meta
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.Eyebrow
import com.watchx.app.ui.HomeRow
import com.watchx.app.ui.Img
import com.watchx.app.ui.PosterCard
import com.watchx.app.ui.PosterSkeleton
import com.watchx.app.ui.SectionHeader
import com.watchx.app.ui.Tab
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.pressable
import com.watchx.app.ui.shimmer
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.delay
import kotlin.math.absoluteValue

@Composable
fun HomeScreen(app: AppState) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    val continueList = profile.continueWatching.filter { it.parsed != null }.take(15)

    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 150.dp)) {
        item { TopBar(app) }
        item {
            Column(Modifier.padding(horizontal = 20.dp, vertical = 12.dp)) {
                Eyebrow("Bem-vindo ao seu clube", color = Wx.muted)
                Spacer(Modifier.height(4.dp))
                Text(
                    buildAnnotatedString {
                        append("Oi, ${profile.name}")
                        withStyle(SpanStyle(color = Wx.lavender)) { append(".") }
                    },
                    style = MaterialTheme.typography.displayMedium,
                )
            }
        }
        item { HeroPager(app, app.hero) }
        if (continueList.isNotEmpty()) {
            item { Spacer(Modifier.height(30.dp)); SectionHeader("De onde você parou", "Seu play, sua memória") }
            item {
                LazyRow(contentPadding = PaddingValues(horizontal = 20.dp, vertical = 14.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    items(continueList, key = { it.selection.toString().hashCode() }) { h -> ContinueCard(app, h) }
                }
            }
        }
        item { Spacer(Modifier.height(18.dp)); RoomPromo(app) }
        app.homeRows.forEach { row ->
            item(key = "row-" + row.id) { Spacer(Modifier.height(30.dp)); RowSection(app, row, profile.favorites) }
        }
    }
}

@Composable
private fun RowSection(app: AppState, row: HomeRow, favorites: List<Meta>) {
    if (!row.loading && row.items.isEmpty() && row.error == null) return
    SectionHeader(row.title, row.eyebrow, action = if (row.id == "open") null else "Explorar", onAction = { app.goTab(Tab.Explore) })
    LazyRow(contentPadding = PaddingValues(horizontal = 20.dp, vertical = 14.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        when {
            row.loading -> items(6) { PosterSkeleton() }
            row.error != null -> item {
                Column(Modifier.width(280.dp).clip(RoundedCornerShape(18.dp)).background(Wx.panel).padding(16.dp)) {
                    Text("O catálogo não carregou.", style = MaterialTheme.typography.titleSmall)
                    Text(row.error, style = MaterialTheme.typography.bodySmall, maxLines = 2)
                    Spacer(Modifier.height(10.dp))
                    WxButton("Tentar novamente", { app.loadHome(force = true) }, style = BtnStyle.Secondary, small = true, icon = "refresh")
                }
            }
            else -> items(row.items.take(20), key = { row.id + it.key }) { m ->
                PosterCard(
                    m, onClick = { app.openDetails(m, "${row.id}:${m.key}") },
                    favorite = favorites.any { it.id == m.id && it.type == m.type },
                    onFavorite = { app.store.favorite(m) },
                    sharedKey = "${row.id}:${m.key}",
                )
            }
        }
    }
}

@Composable
private fun HeroPager(app: AppState, items: List<Meta>) {
    if (items.isEmpty()) {
        Box(Modifier.padding(horizontal = 20.dp).fillMaxWidth().aspectRatio(0.82f).shimmer(RoundedCornerShape(30.dp)))
        return
    }
    val pager = rememberPagerState { items.size }
    LaunchedEffect(pager, items.size) {
        while (true) {
            delay(6500)
            if (!pager.isScrollInProgress) pager.animateScrollToPage((pager.currentPage + 1) % items.size, animationSpec = spring(stiffness = 120f))
        }
    }
    Column {
        HorizontalPager(
            state = pager,
            contentPadding = PaddingValues(horizontal = 20.dp),
            pageSpacing = 12.dp,
            modifier = Modifier.fillMaxWidth(),
        ) { page ->
            val m = items[page]
            val offset = (pager.currentPage - page) + pager.currentPageOffsetFraction
            val fav = app.profile?.isFavorite(m) == true
            Box(
                Modifier
                    .graphicsLayer {
                        val s = lerp(0.9f, 1f, 1f - offset.absoluteValue.coerceIn(0f, 1f))
                        scaleX = s; scaleY = s
                    }
                    .fillMaxWidth()
                    .aspectRatio(0.8f)
                    .clip(RoundedCornerShape(30.dp))
                    .border(1.dp, Color(0x1FFFFFFF), RoundedCornerShape(30.dp))
                    .pressable({ app.openDetails(m, "hero:${m.key}") }, scaleDown = 0.98f)
            ) {
                Img(
                    m.artUrls,
                    Modifier.fillMaxSize().graphicsLayer {
                        translationX = offset * size.width * 0.35f
                        scaleX = 1.15f; scaleY = 1.15f
                    },
                )
                Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0f to Color(0x330D0C10), 0.45f to Color.Transparent, 1f to Color(0xF20D0C10))))
                Column(Modifier.align(Alignment.BottomStart).padding(22.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Pill("EM ALTA", Wx.gold, "spark")
                        if (m.imdbRating.isNotEmpty()) Pill("★ ${m.imdbRating}", Wx.text)
                    }
                    Spacer(Modifier.height(10.dp))
                    Text(m.name, style = MaterialTheme.typography.headlineLarge.copy(fontSize = 30.sp, lineHeight = 33.sp), maxLines = 2, overflow = TextOverflow.Ellipsis)
                    Spacer(Modifier.height(6.dp))
                    Text(
                        listOfNotNull(m.releaseInfo.ifEmpty { null }, m.genres.take(2).joinToString(" · ").ifEmpty { null }).joinToString("  ·  "),
                        style = MaterialTheme.typography.bodyMedium, color = Color(0xCCF5F5FC), maxLines = 1,
                    )
                    Spacer(Modifier.height(16.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        WxButton("Assistir", { app.openDetails(m, "hero:${m.key}") }, icon = "play", modifier = Modifier.weight(1f))
                        Spacer(Modifier.width(10.dp))
                        Box(
                            Modifier.size(50.dp).clip(CircleShape).background(Color(0x26FFFFFF)).border(1.dp, Color(0x33FFFFFF), CircleShape).pressable({ app.store.favorite(m) }, scaleDown = 0.85f),
                            contentAlignment = Alignment.Center,
                        ) { WxIcon(if (fav) "check" else "plus", size = 21.dp, tint = if (fav) Wx.mint else Color.White) }
                    }
                }
            }
        }
        Spacer(Modifier.height(14.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
            repeat(items.size) { i ->
                val sel = pager.currentPage == i
                val w by animateDpAsState(if (sel) 22.dp else 7.dp, spring(dampingRatio = 0.6f), label = "dot")
                Box(Modifier.padding(horizontal = 3.dp).height(7.dp).width(w).clip(CircleShape).background(if (sel) Wx.lavender else Color(0x33FFFFFF)))
            }
        }
    }
}

@Composable
private fun ContinueCard(app: AppState, h: HistoryEntry) {
    val sel = h.parsed ?: return
    val m = sel.media
    Column(Modifier.width(270.dp)) {
        Box(
            Modifier.fillMaxWidth().aspectRatio(16f / 9f).clip(RoundedCornerShape(20.dp)).border(1.dp, Color(0x1FFFFFFF), RoundedCornerShape(20.dp))
                .pressable({ app.play(sel, h.position.toLong(), null) }, scaleDown = 0.96f)
        ) {
            Img(m.artUrls, Modifier.fillMaxSize())
            Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color.Transparent, Color(0xD90D0C10)))))
            Box(
                Modifier.align(Alignment.Center).size(46.dp).clip(CircleShape).background(Color(0x40FFFFFF)).border(1.dp, Color(0x55FFFFFF), CircleShape),
                contentAlignment = Alignment.Center,
            ) { WxIcon("play", size = 18.dp, tint = Color.White) }
            Box(
                Modifier.align(Alignment.TopEnd).padding(8.dp).size(28.dp).clip(CircleShape).background(Color(0x990D0C10)).pressable({ app.store.removeHistory(sel.videoId) }, scaleDown = 0.8f),
                contentAlignment = Alignment.Center,
            ) { WxIcon("close", size = 13.dp, tint = Color.White) }
            Column(Modifier.align(Alignment.BottomStart).fillMaxWidth().padding(12.dp)) {
                Text(
                    listOfNotNull(episodeLabel(sel.videoId), if (h.duration > 0) remaining(h.position, h.duration) else null).joinToString("  ·  "),
                    fontSize = 11.sp, color = Color(0xCCFFFFFF), fontWeight = FontWeight.W700,
                )
                Spacer(Modifier.height(7.dp))
                Box(Modifier.fillMaxWidth().height(4.dp).clip(RoundedCornerShape(2.dp)).background(Color(0x40FFFFFF))) {
                    Box(Modifier.fillMaxWidth(h.fraction.coerceAtLeast(0.03f)).height(4.dp).clip(RoundedCornerShape(2.dp)).background(Wx.lavender))
                }
            }
        }
        Spacer(Modifier.height(9.dp))
        Text(m.name, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun RoomPromo(app: AppState) {
    val room by app.roomState.collectAsState()
    Box(
        Modifier.padding(horizontal = 20.dp).fillMaxWidth().clip(RoundedCornerShape(30.dp)).background(Wx.cream)
    ) {
        Column(Modifier.padding(22.dp)) {
            Text("BONS PLAYS. MELHORES COMPANHIAS.", fontSize = 9.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.6.sp, color = Color(0xFF7A6F86))
            Spacer(Modifier.height(10.dp))
            Text(
                if (room.active) "Sua turma está\nna sala." else "Esse play pode\nser junto.",
                style = MaterialTheme.typography.headlineLarge.copy(fontSize = 32.sp, lineHeight = 34.sp), color = Wx.onPrimary,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                if (room.active) "${room.peers.size} pessoas em ${room.name}." else "Convide seus amigos, abra uma chamada e assistam sincronizados.",
                style = MaterialTheme.typography.bodyMedium, color = Color(0xFF5E5568),
            )
            Spacer(Modifier.height(16.dp))
            Box(Modifier.fillMaxWidth().height(170.dp)) {
                Orbit(Modifier.align(Alignment.Center).width(230.dp))
            }
            Spacer(Modifier.height(10.dp))
            WxButton(if (room.active) "Abrir sala" else "Criar sala", { app.goTab(Tab.Rooms) }, icon = "users", modifier = Modifier.fillMaxWidth())
        }
    }
}
