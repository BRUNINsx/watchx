package com.watchx.app.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SharedTransitionLayout
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.player.PlayerScreen
import com.watchx.app.player.PlayerSurfaceOnly
import com.watchx.app.ui.screens.DetailsScreen
import com.watchx.app.ui.screens.ExploreScreen
import com.watchx.app.ui.screens.HomeScreen
import com.watchx.app.ui.screens.LibraryScreen
import com.watchx.app.ui.screens.OnboardingScreen
import com.watchx.app.ui.screens.ProfilesScreen
import com.watchx.app.ui.screens.RoomsScreen
import com.watchx.app.ui.screens.SettingsScreen
import com.watchx.app.ui.screens.AddonsScreen
import com.watchx.app.ui.screens.YoutubeScreen
import com.watchx.app.ui.theme.Wx
import androidx.compose.ui.platform.testTag
import kotlin.math.cos
import kotlin.math.sin

@Composable
fun WatchXRoot(app: AppState) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId }

    if (app.pipMode && app.route != Route.Player) {
        PlayerSurfaceOnly(app)
        return
    }

    Box(Modifier.fillMaxSize().background(Wx.bg)) {
        AnimatedContent(
            targetState = profile == null,
            transitionSpec = { fadeIn(tween(500)) togetherWith fadeOut(tween(300)) },
            label = "gate",
        ) { needsProfile ->
            if (needsProfile) OnboardingScreen(app) else AppRoutes(app)
        }
        if (!app.pipMode) ToastHost(app)
        if (app.showIntro && !app.pipMode) IntroOverlay { app.showIntro = false }
    }
}

@Composable
private fun AppRoutes(app: AppState) {
    BackHandler(enabled = app.stack.size > 1 || app.tab != Tab.Home) { app.back() }
    LaunchedEffect(app.profile?.id, app.profile?.addons?.size) { app.loadHome() }
    SharedTransitionLayout {
        AnimatedContent(
            targetState = app.route,
            transitionSpec = {
                val toPlayer = targetState == Route.Player
                val fromPlayer = initialState == Route.Player
                when {
                    toPlayer -> (fadeIn(tween(320)) + slideInVertically(tween(420, easing = FastOutSlowInEasing)) { it / 6 }) togetherWith fadeOut(tween(250))
                    fromPlayer -> fadeIn(tween(300)) togetherWith (fadeOut(tween(260)) + slideOutVertically(tween(320)) { it / 6 })
                    else -> (fadeIn(tween(340, delayMillis = 40)) + scaleIn(tween(380, easing = FastOutSlowInEasing), initialScale = 0.97f)) togetherWith
                        (fadeOut(tween(220)) + scaleOut(tween(300), targetScale = 1.02f))
                }
            },
            label = "routes",
            contentKey = { r -> if (r is Route.Details) "details:" + r.meta.key else r.toString() },
        ) { route ->
            CompositionLocalProvider(LocalShared provides this@SharedTransitionLayout, LocalRouteScope provides this) {
                when (route) {
                    Route.Main -> MainShell(app)
                    is Route.Details -> DetailsScreen(app, route.meta, route.sharedKey)
                    Route.Player -> PlayerScreen(app)
                    Route.Settings -> SettingsScreen(app)
                    Route.Addons -> AddonsScreen(app)
                    Route.Profiles -> ProfilesScreen(app)
                }
            }
        }
    }
}

@Composable
private fun MainShell(app: AppState) {
    val room by app.roomState.collectAsState()
    Box(Modifier.fillMaxSize()) {
        Aurora()
        AnimatedContent(
            targetState = app.tab,
            transitionSpec = {
                val dir = if (targetState.ordinal > initialState.ordinal) 1 else -1
                (fadeIn(tween(280, delayMillis = 60)) + slideInVertically(tween(360, easing = FastOutSlowInEasing)) { 28 * dir }) togetherWith
                    fadeOut(tween(160))
            },
            label = "tabs",
        ) { tab ->
            when (tab) {
                Tab.Home -> HomeScreen(app)
                Tab.Explore -> ExploreScreen(app)
                Tab.Youtube -> YoutubeScreen(app)
                Tab.Rooms -> RoomsScreen(app)
                Tab.Library -> LibraryScreen(app)
            }
        }
        Column(Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            AnimatedVisibility(
                visible = room.active && app.tab != Tab.Rooms,
                enter = fadeIn() + slideInVertically { it },
                exit = fadeOut() + slideOutVertically { it },
            ) { RoomMiniBar(app) }
            val player by app.player.ui.collectAsState()
            AnimatedVisibility(
                visible = !room.active && player.casting != null && player.selection != null,
                enter = fadeIn() + slideInVertically { it },
                exit = fadeOut() + slideOutVertically { it },
            ) { CastMiniBar(app) }
            FloatingNav(app)
        }
    }
}

/** Slow drifting light blobs in the WatchX colours behind the content. */
@Composable
fun Aurora(modifier: Modifier = Modifier, intensity: Float = 1f) {
    val t = rememberInfiniteTransition(label = "aurora")
    val phase by t.animateFloat(0f, (2 * Math.PI).toFloat(), infiniteRepeatable(tween(22000, easing = LinearEasing)), label = "p")
    Canvas(modifier.fillMaxWidth().height(520.dp)) {
        val w = size.width
        fun blob(cx: Float, cy: Float, r: Float, c: Color) = drawCircle(
            Brush.radialGradient(listOf(c, Color.Transparent), center = Offset(cx, cy), radius = r), r, Offset(cx, cy),
        )
        blob(w * (0.15f + 0.08f * cos(phase)), 90f + 40f * sin(phase), w * 0.75f, Wx.primary.copy(alpha = 0.20f * intensity))
        blob(w * (0.9f + 0.06f * sin(phase * 2)), 160f + 50f * cos(phase), w * 0.6f, Wx.pink.copy(alpha = 0.09f * intensity))
        blob(w * (0.55f + 0.1f * sin(phase)), 380f + 30f * cos(phase * 2), w * 0.55f, Wx.mint.copy(alpha = 0.06f * intensity))
    }
}

@Composable
private fun FloatingNav(app: AppState) {
    val room by app.roomState.collectAsState()
    Row(
        Modifier
            .padding(horizontal = 14.dp)
            .shadow(24.dp, RoundedCornerShape(30.dp), spotColor = Color(0x669C74FF))
            .clip(RoundedCornerShape(30.dp))
            .background(Color(0xF2181421))
            .border(1.dp, Color(0x26C2B4FF), RoundedCornerShape(30.dp))
            .padding(6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Tab.entries.forEach { t ->
            val selected = app.tab == t
            val bg by animateColorAsState(if (selected) Wx.lavender else Color.Transparent, tween(260), label = "bg")
            val fg by animateColorAsState(if (selected) Wx.onPrimary else Wx.muted, tween(260), label = "fg")
            Row(
                Modifier
                    .clip(RoundedCornerShape(24.dp))
                    .background(bg)
                    .pressable({ app.goTab(t) }, scaleDown = 0.9f)
                    .padding(horizontal = 14.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box {
                    WxIcon(t.icon, size = 21.dp, tint = fg)
                    if (t == Tab.Rooms && room.active) Box(Modifier.align(Alignment.TopEnd).size(7.dp).clip(CircleShape).background(Wx.mint))
                }
                AnimatedVisibility(
                    visible = selected,
                    enter = expandHorizontally(spring(dampingRatio = 0.7f, stiffness = Spring.StiffnessMediumLow)) + fadeIn(),
                    exit = shrinkHorizontally(spring(stiffness = Spring.StiffnessMedium)) + fadeOut(),
                ) {
                    Text(t.label, color = fg, style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(start = 7.dp), maxLines = 1)
                }
            }
        }
    }
}

@Composable
private fun RoomMiniBar(app: AppState) {
    val room by app.roomState.collectAsState()
    val call by app.call.state.collectAsState()
    val player by app.player.ui.collectAsState()
    Row(
        Modifier
            .padding(horizontal = 18.dp)
            .padding(bottom = 10.dp)
            .widthIn(max = 460.dp)
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(Brush.horizontalGradient(listOf(Color(0xF22A1F3D), Color(0xF21B1724))))
            .border(1.dp, Color(0x33C2B4FF), RoundedCornerShape(22.dp))
            .pressable({ if (player.selection != null) app.navigate(Route.Player) else app.goTab(Tab.Rooms) })
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        LiveDot()
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(room.name, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                (player.selection?.media?.name?.let { "▶ $it · " } ?: "") + "${room.peers.size} na sala",
                style = MaterialTheme.typography.bodySmall, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        if (call.joined) {
            IconBtn(if (call.muted) "micoff" else "mic", { app.call.toggleMute() }, size = 38.dp, iconSize = 18.dp,
                bg = if (call.muted) Color(0x33F19AA8) else Color(0x338DDCC4), tint = if (call.muted) Wx.danger else Wx.mint)
        } else {
            Box(Modifier.clip(RoundedCornerShape(12.dp)).background(Color(0x1FC2B4FF)).padding(horizontal = 10.dp, vertical = 6.dp)) {
                Text(if (player.selection != null) "Voltar ao play" else "Abrir sala", color = Wx.lavender, fontSize = 11.sp, fontWeight = FontWeight.W800)
            }
        }
    }
}

/** Shown on the main screens while a video plays on the TV: back to the controls in one tap. */
@Composable
private fun CastMiniBar(app: AppState) {
    val player by app.player.ui.collectAsState()
    val sel = player.selection ?: return
    Row(
        Modifier
            .padding(horizontal = 18.dp)
            .padding(bottom = 10.dp)
            .widthIn(max = 460.dp)
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(Brush.horizontalGradient(listOf(Color(0xF22A1F3D), Color(0xF21B1724))))
            .border(1.dp, Color(0x33C2B4FF), RoundedCornerShape(22.dp))
            .pressable({ app.navigate(Route.Player) })
            .testTag("cast-minibar")
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        WxIcon("cast", size = 20.dp, tint = Wx.lavender)
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(
                sel.media.name + (com.watchx.app.ui.screens.episodeLabel(sel.videoId)?.let { " · $it" } ?: ""),
                style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Text("Na ${player.casting}", style = MaterialTheme.typography.bodySmall, color = Wx.lavender, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        IconBtn(if (player.playing) "pause" else "play", { if (player.playing) app.player.pause() else app.player.play() },
            size = 38.dp, iconSize = 18.dp, bg = Color(0x1FC2B4FF), tint = Wx.lavender)
    }
}

@Composable
private fun ToastHost(app: AppState) {
    val toast by app.toast.collectAsState()
    Box(Modifier.fillMaxSize().statusBarsPadding().padding(top = 10.dp), contentAlignment = Alignment.TopCenter) {
        AnimatedContent(
            targetState = toast,
            transitionSpec = {
                (fadeIn(tween(220)) + slideInVertically(spring(dampingRatio = 0.7f)) { -it }) togetherWith
                    (fadeOut(tween(180)) + slideOutVertically(tween(220)) { -it / 2 })
            },
            contentKey = { it?.id },
            label = "toast",
        ) { t ->
            if (t != null) {
                val (accent, icon) = when (t.kind) {
                    ToastKind.Error -> Wx.danger to "info"
                    ToastKind.Success -> Wx.mint to "check"
                    ToastKind.Info -> Wx.lavender to "spark"
                }
                Row(
                    Modifier
                        .padding(horizontal = 18.dp)
                        .widthIn(max = 520.dp)
                        .shadow(18.dp, RoundedCornerShape(20.dp))
                        .clip(RoundedCornerShape(20.dp))
                        .background(Color(0xFA1E1929))
                        .border(1.dp, accent.copy(alpha = 0.35f), RoundedCornerShape(20.dp))
                        .pressable({ app.dismissToast() })
                        .padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(Modifier.size(28.dp).clip(CircleShape).background(accent.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) {
                        WxIcon(icon, size = 15.dp, tint = accent)
                    }
                    Spacer(Modifier.width(10.dp))
                    Text(t.text, style = MaterialTheme.typography.bodyMedium, color = Wx.text, maxLines = 3, overflow = TextOverflow.Ellipsis)
                }
            } else Spacer(Modifier.height(1.dp))
        }
    }
}
