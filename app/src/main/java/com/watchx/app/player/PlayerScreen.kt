package com.watchx.app.player

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.media.AudioManager
import android.provider.Settings as SysSettings
import android.view.WindowManager
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.platform.testTag
import androidx.compose.animation.animateColorAsState
import kotlinx.coroutines.launch
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.watchx.app.Graph
import com.watchx.app.MainActivity
import com.watchx.app.core.Settings
import com.watchx.app.room.RoomState
import com.watchx.app.ui.AppState
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.Img
import com.watchx.app.ui.LiveDot
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tag
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxChip
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.WxSheet
import com.watchx.app.ui.pressable
import com.watchx.app.ui.screens.RoomPanel
import com.watchx.app.ui.screens.SourceFilter
import com.watchx.app.ui.screens.SourceRequest
import com.watchx.app.ui.screens.SourcesSheet
import com.watchx.app.ui.screens.colorFor
import com.watchx.app.ui.screens.episodeLabel
import com.watchx.app.ui.screens.fmtTime
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.delay
import kotlin.math.abs
import kotlin.math.roundToInt

fun Context.findActivity(): Activity? {
    var c: Context? = this
    while (c is ContextWrapper) { if (c is Activity) return c; c = c.baseContext }
    return null
}

@Composable
fun PlayerSurfaceOnly(app: AppState) {
    val s = app.profile?.settings ?: Settings()
    VideoSurface(app.player, s.resizeMode, s.subtitleScale, 0f, Modifier.fillMaxSize())
}

@Composable
fun PlayerScreen(app: AppState) {
    val controller = app.player
    val ui by controller.ui.collectAsState()
    val room by app.roomState.collectAsState()
    val data by app.store.data.collectAsState()
    val settings = data.profiles.firstOrNull { it.id == data.activeId }?.settings ?: Settings()
    val ctx = LocalContext.current
    val activity = remember(ctx) { ctx.findActivity() }
    val landscape = LocalConfiguration.current.orientation == Configuration.ORIENTATION_LANDSCAPE
    val view = LocalView.current
    val fs = landscape || app.pipMode

    DisposableEffect(Unit) {
        view.keepScreenOn = true
        onDispose {
            view.keepScreenOn = false
            activity?.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            activity?.window?.let { w ->
                WindowCompat.getInsetsController(w, w.decorView).show(WindowInsetsCompat.Type.systemBars())
                w.attributes = w.attributes.apply { screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE }
            }
        }
    }
    LaunchedEffect(fs) {
        val w = activity?.window ?: return@LaunchedEffect
        val c = WindowCompat.getInsetsController(w, w.decorView)
        if (fs) {
            c.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            c.hide(WindowInsetsCompat.Type.systemBars())
        } else c.show(WindowInsetsCompat.Type.systemBars())
    }
    // Watching alone: go straight to landscape, like a cinema.
    LaunchedEffect(Unit) { if (!room.active && !app.pipMode) activity?.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE }

    val toggleFullscreen = {
        activity?.requestedOrientation = if (landscape) ActivityInfo.SCREEN_ORIENTATION_USER_PORTRAIT else ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
    }
    BackHandler {
        if (landscape && room.active) activity?.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_USER_PORTRAIT else app.back()
    }

    Box(Modifier.fillMaxSize().background(if (fs) Color.Black else Wx.bg)) {
        Column(Modifier.fillMaxSize()) {
            PlayerStage(
                app, ui, room, settings, fullscreen = fs, pip = app.pipMode,
                modifier = if (fs) Modifier.fillMaxSize() else Modifier.fillMaxWidth().background(Color.Black).statusBarsPadding().aspectRatio(16f / 9f),
                onFullscreen = toggleFullscreen,
            )
            if (!fs) {
                if (room.active) RoomPanel(app, Modifier.weight(1f).navigationBarsPadding().imePadding().padding(top = 14.dp))
                else SoloInfo(app, Modifier.weight(1f))
            }
        }
    }
}

private enum class Sheet { Tracks, More, Cast, Sources }

@Composable
private fun PlayerStage(
    app: AppState, ui: PlayerUi, room: RoomState, settings: Settings, fullscreen: Boolean, pip: Boolean,
    modifier: Modifier, onFullscreen: () -> Unit,
) {
    val controller = app.player
    val ctx = LocalContext.current
    val activity = remember(ctx) { ctx.findActivity() }
    val density = LocalDensity.current

    var visible by remember { mutableStateOf(true) }
    var touch by remember { mutableLongStateOf(0L) }
    var locked by remember { mutableStateOf(false) }
    var lockHint by remember { mutableIntStateOf(0) }
    var pos by remember { mutableLongStateOf(0L) }
    var dur by remember { mutableLongStateOf(0L) }
    var buf by remember { mutableLongStateOf(0L) }
    var drag by remember { mutableStateOf<Float?>(null) }
    var flashSide by remember { mutableIntStateOf(0) }
    var flashAmount by remember { mutableIntStateOf(0) }
    var flashKey by remember { mutableIntStateOf(0) }
    var indicator by remember { mutableStateOf<Pair<String, Float>?>(null) }
    var boost by remember { mutableStateOf(false) }
    var sheet by remember { mutableStateOf<Sheet?>(null) }
    var srcFilter by remember { mutableStateOf(SourceFilter.All) }
    val canSwitch = ui.selection?.media?.let { !it.isYoutube && it.directUrl.isEmpty() } == true && !ui.following
    val openSources: (SourceFilter) -> Unit = { f -> srcFilter = f; sheet = Sheet.Sources }
    var chatOpen by remember { mutableStateOf(false) }
    var showRemaining by remember { mutableStateOf(false) }
    var resumeChip by remember(ui.generation) { mutableStateOf(ui.resumedFrom > 0) }
    var peek by remember { mutableStateOf<com.watchx.app.core.ChatMessage?>(null) }
    val skip = settings.skipSeconds.coerceIn(5, 60)

    LaunchedEffect(Unit) {
        while (true) {
            pos = controller.positionNow(); dur = controller.durationNow(); buf = controller.bufferedNow()
            delay(if (drag != null) 500 else 250)
        }
    }
    LaunchedEffect(visible, touch, ui.playing, sheet, drag, chatOpen) {
        if (visible && ui.playing && sheet == null && drag == null && !chatOpen) { delay(3800); visible = false }
    }
    LaunchedEffect(flashKey) { if (flashKey > 0) { delay(750); flashSide = 0; flashAmount = 0 } }
    LaunchedEffect(lockHint) { if (lockHint > 0) delay(2600) }
    LaunchedEffect(resumeChip) { if (resumeChip) { delay(8000); resumeChip = false } }
    LaunchedEffect(room.chat.size) {
        val m = room.chat.lastOrNull()
        if (m != null && !m.system && m.sender != room.ownId && fullscreen && !chatOpen) { peek = m; delay(5200); if (peek == m) peek = null }
    }

    fun bump() { touch = System.nanoTime(); visible = true }
    fun guard(block: () -> Unit) {
        if (ui.following) app.toast("Só o anfitrião controla o play.") else block()
    }
    fun doubleSeek(dir: Int) = guard {
        controller.seekBy(dir * skip * 1000L)
        if (flashSide == dir) flashAmount += skip else { flashSide = dir; flashAmount = skip }
        flashKey++
    }
    val audio = remember { ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager }

    Box(modifier.background(Color.Black)) {
        VideoSurface(
            controller, settings.resizeMode, settings.subtitleScale,
            subtitleLift = when {
                pip -> 0f
                visible -> 0.07f
                ui.skipOffer?.subtle == false && !ui.following -> 0.1f // above the Pular abertura button
                else -> 0f
            },
            modifier = Modifier.fillMaxSize(),
        )
        AnimatedVisibility(ui.casting != null, enter = fadeIn(tween(500)), exit = fadeOut(tween(400)), modifier = Modifier.fillMaxSize()) {
            CastingLayer(ui, showLabel = !visible || locked, fullscreen = fullscreen)
        }

        if (!pip) {
            // Gesture layer: taps, double taps, long press 2x, vertical swipes for light and volume.
            Box(
                Modifier.fillMaxSize()
                    .pointerInput(ui.following, locked, ui.mode, ui.playing) {
                        detectTapGestures(
                            onTap = { if (locked) lockHint++ else { if (visible) visible = false else bump() } },
                            onDoubleTap = { o ->
                                if (!locked) {
                                    val third = size.width / 3f
                                    when {
                                        o.x < third -> doubleSeek(-1)
                                        o.x > third * 2 -> doubleSeek(1)
                                        else -> guard { controller.toggle(); bump() }
                                    }
                                }
                            },
                            onLongPress = {
                                if (!locked && !ui.following && !app.roomState.value.active && ui.playing && ui.mode == PlayMode.Exo) {
                                    boost = true; controller.setSpeed(2f)
                                }
                            },
                            onPress = {
                                tryAwaitRelease()
                                if (boost) { boost = false; controller.setSpeed(1f) }
                            },
                        )
                    }
                    .pointerInput(fullscreen, locked) {
                        if (!fullscreen || locked) return@pointerInput
                        var side = 0
                        var start = 0f
                        var total = 0f
                        detectVerticalDragGestures(
                            onDragStart = { o ->
                                side = if (o.x < size.width / 2f) -1 else 1
                                total = 0f
                                start = if (side < 0) currentBrightness(activity) else audio.getStreamVolume(AudioManager.STREAM_MUSIC) / audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC).toFloat()
                            },
                            onVerticalDrag = { ch, dy ->
                                ch.consume()
                                total += dy
                                val v = (start - total / (size.height * 0.85f)).coerceIn(0f, 1f)
                                if (side < 0) {
                                    activity?.window?.let { w -> w.attributes = w.attributes.apply { screenBrightness = v.coerceAtLeast(0.01f) } }
                                    indicator = "sun" to v
                                } else {
                                    val max = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                                    audio.setStreamVolume(AudioManager.STREAM_MUSIC, (v * max).roundToInt(), 0)
                                    indicator = (if (v == 0f) "mute" else "speaker") to v
                                }
                            },
                            onDragEnd = { indicator = null },
                            onDragCancel = { indicator = null },
                        )
                    }
            )

            // Double-tap ripples.
            Row(Modifier.fillMaxSize()) {
                SeekFlash(Modifier.weight(1f), flashSide == -1, -1, flashAmount)
                Spacer(Modifier.weight(0.6f))
                SeekFlash(Modifier.weight(1f), flashSide == 1, 1, flashAmount)
            }

            // Controls.
            AnimatedVisibility(visible && !locked, enter = fadeIn(tween(220)), exit = fadeOut(tween(320)), modifier = Modifier.fillMaxSize()) {
                Box(Modifier.fillMaxSize()) {
                    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0f to Color(0xB3000000), 0.28f to Color.Transparent, 0.62f to Color.Transparent, 1f to Color(0xD9000000))))
                    // Top
                    Row(
                        Modifier.fillMaxWidth().align(Alignment.TopCenter).padding(horizontal = if (fullscreen) 28.dp else 10.dp, vertical = if (fullscreen) 18.dp else 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        IconBtn("back", { app.back() }, size = 40.dp, iconSize = 19.dp, bg = Color(0x33000000), border = Color.Transparent, tint = Color.White)
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            val sel = ui.selection
                            Text(sel?.media?.name ?: "", color = Color.White, fontWeight = FontWeight.W800, fontSize = if (fullscreen) 17.sp else 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            val sub = listOfNotNull(sel?.videoId?.let { episodeLabel(it) }, sel?.stream?.quality?.ifEmpty { null }, if (ui.isTorrent) "torrent" else null).joinToString("  ·  ")
                            if (ui.casting != null) Row(verticalAlignment = Alignment.CenterVertically) {
                                WxIcon("cast", size = 12.dp, tint = Wx.lavender)
                                Spacer(Modifier.width(5.dp))
                                Text(if (ui.castReady) "Na ${ui.casting}" else "Conectando a ${ui.casting}…", color = Wx.lavender, fontSize = 12.sp, fontWeight = FontWeight.W700, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            } else if (sub.isNotEmpty()) Text(sub, color = Color(0xB3FFFFFF), fontSize = 12.sp, maxLines = 1)
                        }
                        if (room.active) {
                            Row(
                                Modifier.clip(RoundedCornerShape(50)).background(Color(0x33000000)).border(1.dp, Color(0x33FFFFFF), RoundedCornerShape(50)).padding(horizontal = 10.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                LiveDot(if (room.connected) Wx.mint else Wx.gold, 7.dp)
                                Spacer(Modifier.width(6.dp))
                                Text(if (room.isHost) "Você controla" else "Sincronizado", color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.W700)
                            }
                            Spacer(Modifier.width(6.dp))
                        }
                        IconBtn("cast", { sheet = Sheet.Cast }, Modifier.testTag("cast-btn"), size = 40.dp, iconSize = 19.dp, bg = if (ui.casting != null) Wx.lavender else Color.Transparent, border = Color.Transparent, tint = if (ui.casting != null) Wx.onPrimary else Color.White)
                        if (ui.mode == PlayMode.Exo && ui.casting == null) IconBtn("cc", { sheet = Sheet.Tracks }, Modifier.testTag("cc-btn"), size = 40.dp, iconSize = 19.dp, bg = Color.Transparent, border = Color.Transparent, tint = Color.White)
                        if (ui.casting == null) IconBtn("pip", { (activity as? MainActivity)?.enterPip() }, size = 40.dp, iconSize = 19.dp, bg = Color.Transparent, border = Color.Transparent, tint = Color.White)
                        IconBtn("more", { sheet = Sheet.More }, size = 40.dp, iconSize = 19.dp, bg = Color.Transparent, border = Color.Transparent, tint = Color.White)
                    }
                    // Center
                    if (!ui.loading && ui.error == null && !ui.buffering) Row(Modifier.align(Alignment.Center), verticalAlignment = Alignment.CenterVertically) {
                        val big = if (fullscreen) 76.dp else 60.dp
                        IconBtn("replay", { guard { controller.seekBy(-skip * 1000L); bump() } }, size = big * 0.7f, iconSize = 24.dp, bg = Color(0x26000000), border = Color.Transparent, tint = Color.White)
                        Spacer(Modifier.width(if (fullscreen) 44.dp else 26.dp))
                        Box(
                            Modifier.size(big).clip(CircleShape).background(Color(0xF2FFFFFF)).pressable({ guard { controller.toggle(); bump() } }, scaleDown = 0.88f),
                            contentAlignment = Alignment.Center,
                        ) {
                            AnimatedContent(ui.playing, transitionSpec = { (scaleIn(spring(dampingRatio = 0.55f)) + fadeIn()) togetherWith (scaleOut() + fadeOut()) }, label = "pp") { playing ->
                                WxIcon(if (playing) "pause" else "play", size = if (fullscreen) 30.dp else 24.dp, tint = Wx.onPrimary)
                            }
                        }
                        Spacer(Modifier.width(if (fullscreen) 44.dp else 26.dp))
                        IconBtn("fwd", { guard { controller.seekBy(skip * 1000L); bump() } }, size = big * 0.7f, iconSize = 24.dp, bg = Color(0x26000000), border = Color.Transparent, tint = Color.White)
                    }
                    // Bottom
                    Column(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(horizontal = if (fullscreen) 28.dp else 12.dp).padding(bottom = if (fullscreen) 16.dp else 4.dp)) {
                        val shown = drag?.let { (it * dur).toLong() } ?: pos
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(fmtTime(shown), color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.W700)
                            Spacer(Modifier.weight(1f))
                            if (dur > 0) Text(
                                if (showRemaining) "−" + fmtTime(dur - shown) else fmtTime(dur), color = Color(0xB3FFFFFF), fontSize = 12.sp, fontWeight = FontWeight.W700,
                                modifier = Modifier.pressable({ showRemaining = !showRemaining }, scaleDown = 0.9f),
                            )
                        }
                        SeekBar(
                            position = pos, duration = dur, buffered = buf, drag = drag,
                            onDrag = { f -> if (ui.following) { if (drag == null) app.toast("Só o anfitrião controla o play.") } else { drag = f; touch = System.nanoTime() } },
                            onRelease = { f -> drag = null; if (!ui.following && dur > 0) controller.seekTo((f * dur).toLong()) },
                        )
                        if (fullscreen || ui.mode == PlayMode.Exo || room.active) Row(verticalAlignment = Alignment.CenterVertically) {
                            val small = 38.dp
                            IconBtn("lock", { locked = true; lockHint++ }, size = small, iconSize = 17.dp, bg = Color.Transparent, border = Color.Transparent, tint = Color.White)
                            if (ui.mode == PlayMode.Exo && !room.active && ui.casting == null) {
                                Box(
                                    Modifier.height(small).clip(RoundedCornerShape(19.dp)).pressable({ sheet = Sheet.More }).padding(horizontal = 10.dp),
                                    contentAlignment = Alignment.Center,
                                ) { Text("${fmtSpeed(ui.speed)}x", color = Color.White, fontWeight = FontWeight.W800, fontSize = 13.sp) }
                            }
                            if (ui.mode == PlayMode.Exo) IconBtn("aspect", {
                                val next = (settings.resizeMode + 1) % 3
                                app.store.settings { it.copy(resizeMode = next) }
                                app.toast(listOf("Ajustar à tela", "Preencher (zoom)", "Esticar")[next])
                            }, size = small, iconSize = 17.dp, bg = Color.Transparent, border = Color.Transparent, tint = Color.White)
                            if (canSwitch && ui.casting == null) {
                                Row(
                                    Modifier.height(small).clip(RoundedCornerShape(19.dp)).pressable({ openSources(SourceFilter.All) }).padding(horizontal = 10.dp).testTag("sources-btn"),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    WxIcon("layers", size = 17.dp, tint = Color.White)
                                    if (fullscreen) { Spacer(Modifier.width(6.dp)); Text("Fontes", color = Color.White, fontWeight = FontWeight.W700, fontSize = 13.sp) }
                                }
                            }
                            Spacer(Modifier.weight(1f))
                            if (app.nextEpisode() != null && !ui.following) {
                                Row(
                                    Modifier.height(small).clip(RoundedCornerShape(19.dp)).pressable({ app.playNextEpisode() }).padding(horizontal = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    WxIcon("next", size = 17.dp, tint = Color.White)
                                    if (fullscreen) { Spacer(Modifier.width(6.dp)); Text("Próximo", color = Color.White, fontWeight = FontWeight.W700, fontSize = 13.sp) }
                                }
                            }
                            if (room.active && fullscreen) {
                                Box {
                                    IconBtn("chat", { chatOpen = !chatOpen; peek = null }, size = small, iconSize = 18.dp, bg = if (chatOpen) Wx.primary else Color.Transparent, border = Color.Transparent, tint = if (chatOpen) Wx.onPrimary else Color.White)
                                }
                            }
                            IconBtn(if (fullscreen) "shrink" else "expand", onFullscreen, size = small, iconSize = 17.dp, bg = Color.Transparent, border = Color.Transparent, tint = Color.White)
                        }
                    }
                }
            }

            // Time bubble while scrubbing.
            drag?.let { f ->
                BoxWithConstraints(Modifier.fillMaxSize()) {
                    val x = (maxWidth - 56.dp) * f
                    Box(
                        Modifier.align(Alignment.BottomStart).padding(bottom = if (fullscreen) 96.dp else 62.dp).offset(x = x.coerceAtLeast(0.dp) + 0.dp)
                            .clip(RoundedCornerShape(12.dp)).background(Color(0xF2FFFFFF)).padding(horizontal = 10.dp, vertical = 6.dp)
                    ) { Text(fmtTime((f * dur).toLong()), color = Wx.onPrimary, fontWeight = FontWeight.W800, fontSize = 13.sp) }
                }
            }

            // Lock.
            if (locked) {
                var showLock by remember { mutableStateOf(true) }
                LaunchedEffect(lockHint) { showLock = true; delay(2600); showLock = false }
                AnimatedVisibility(showLock, Modifier.align(Alignment.CenterStart).padding(start = 28.dp), enter = fadeIn() + scaleIn(), exit = fadeOut()) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        IconBtn("unlock", { locked = false; bump() }, size = 54.dp, iconSize = 22.dp, bg = Color(0x66000000), border = Color(0x55FFFFFF), tint = Color.White)
                        Spacer(Modifier.height(6.dp))
                        Text("Toque para destravar", color = Color(0xCCFFFFFF), fontSize = 11.sp)
                    }
                }
            }

            // Boost / gesture indicators.
            AnimatedVisibility(boost, Modifier.align(Alignment.TopCenter).padding(top = 24.dp), enter = fadeIn() + slideInVertically { -it }, exit = fadeOut()) {
                Row(Modifier.clip(RoundedCornerShape(50)).background(Color(0x99000000)).padding(horizontal = 14.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("2x", color = Color.White, fontWeight = FontWeight.W800)
                    Spacer(Modifier.width(6.dp))
                    WxIcon("forward", size = 15.dp, tint = Color.White)
                }
            }
            indicator?.let { (icon, v) ->
                Row(
                    Modifier.align(Alignment.TopCenter).padding(top = 30.dp).clip(RoundedCornerShape(50)).background(Color(0xB3000000)).padding(horizontal = 16.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    WxIcon(icon, size = 18.dp, tint = Color.White)
                    Spacer(Modifier.width(12.dp))
                    Box(Modifier.width(130.dp).height(5.dp).clip(RoundedCornerShape(3.dp)).background(Color(0x40FFFFFF))) {
                        Box(Modifier.fillMaxWidth(v).fillMaxHeight().background(Wx.lavender))
                    }
                    Spacer(Modifier.width(10.dp))
                    Text("${(v * 100).roundToInt()}%", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.W700, modifier = Modifier.widthIn(min = 34.dp))
                }
            }

            // Resume chip.
            AnimatedVisibility(
                resumeChip && !ui.loading && ui.error == null, Modifier.align(Alignment.BottomStart).padding(start = if (fullscreen) 28.dp else 12.dp, bottom = if (fullscreen) 110.dp else 70.dp),
                enter = fadeIn() + slideInHorizontally { -it / 2 }, exit = fadeOut(),
            ) {
                Row(
                    Modifier.clip(RoundedCornerShape(50)).background(Color(0xE61B1724)).border(1.dp, Wx.line, RoundedCornerShape(50))
                        .pressable({ controller.seekTo(0); resumeChip = false }).padding(horizontal = 14.dp, vertical = 9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    WxIcon("replay", size = 15.dp, tint = Wx.lavender)
                    Spacer(Modifier.width(8.dp))
                    Text("Continuando de ${fmtTime(ui.resumedFrom)} · ", color = Wx.text, fontSize = 12.sp, fontWeight = FontWeight.W600)
                    Text("Do início", color = Wx.lavender, fontSize = 12.sp, fontWeight = FontWeight.W800)
                }
            }

            // Next episode card near the end.
            val next = app.nextEpisode()
            val nearEnd = next != null && !ui.following && dur > 60_000 && (dur - pos < 40_000 || ui.ended)
            AnimatedVisibility(
                nearEnd && !chatOpen, Modifier.align(Alignment.BottomEnd).padding(end = if (fullscreen) 28.dp else 12.dp, bottom = if (fullscreen) 110.dp else 70.dp),
                enter = fadeIn() + slideInHorizontally { it / 2 }, exit = fadeOut() + slideOutHorizontally { it / 2 },
            ) {
                if (next != null) Row(
                    Modifier.widthIn(max = 320.dp).clip(RoundedCornerShape(20.dp)).background(Color(0xF21B1724)).border(1.dp, Wx.line, RoundedCornerShape(20.dp))
                        .pressable({ app.playNextEpisode() }, scaleDown = 0.97f).padding(10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(Modifier.width(92.dp).aspectRatio(16f / 9f).clip(RoundedCornerShape(12.dp))) {
                        Img(listOf(next.thumbnail) + (ui.meta?.artUrls ?: emptyList()), Modifier.fillMaxSize())
                        Box(Modifier.fillMaxSize().background(Color(0x55000000)), contentAlignment = Alignment.Center) { WxIcon("play", size = 18.dp, tint = Color.White) }
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f, fill = false)) {
                        Text("PRÓXIMO EPISÓDIO", color = Wx.lavender, fontSize = 9.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.2.sp)
                        Text(next.label, color = Wx.text, fontWeight = FontWeight.W800, fontSize = 14.sp)
                        if (next.title.isNotBlank()) Text(next.title, color = Wx.muted, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    Spacer(Modifier.width(6.dp))
                }
            }

            // Skip opening / recap / ending. Known times show on their own; the guessed one only with the controls.
            val offer = ui.skipOffer
            var lastOffer by remember { mutableStateOf<SkipOffer?>(null) }
            if (offer != null) lastOffer = offer
            val skipBottom by animateDpAsState(if (visible) (if (fullscreen) 110.dp else 70.dp) else (if (fullscreen) 36.dp else 16.dp), tween(300), label = "skip")
            AnimatedVisibility(
                offer != null && !ui.following && !chatOpen && !nearEnd && (!offer.subtle || visible),
                Modifier.align(Alignment.BottomEnd).padding(end = if (fullscreen) 28.dp else 12.dp, bottom = skipBottom),
                enter = fadeIn() + slideInHorizontally { it / 2 }, exit = fadeOut() + slideOutHorizontally { it / 2 },
            ) {
                val o = lastOffer
                if (o != null) Row(
                    Modifier.clip(RoundedCornerShape(14.dp)).background(Color(0xF2F5F5FC))
                        .pressable({ guard { controller.takeSkip(); bump() } }, scaleDown = 0.95f)
                        .testTag("skip-btn").padding(horizontal = 16.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(o.label, color = Color(0xFF14111B), fontWeight = FontWeight.W800, fontSize = 14.sp)
                    Spacer(Modifier.width(8.dp))
                    WxIcon(if (o.next) "next" else "forward", size = 16.dp, tint = Color(0xFF14111B))
                }
            }

            // Chat peek (landscape, room).
            AnimatedVisibility(
                peek != null && !chatOpen, Modifier.align(Alignment.CenterStart).padding(start = 28.dp),
                enter = fadeIn() + slideInHorizontally { -it }, exit = fadeOut() + slideOutHorizontally { -it },
            ) {
                peek?.let { m ->
                    Row(
                        Modifier.widthIn(max = 300.dp).clip(RoundedCornerShape(18.dp)).background(Color(0xCC15121C)).pressable({ chatOpen = true; peek = null }).padding(horizontal = 12.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        com.watchx.app.ui.Avatar(m.name, colorFor(m.sender), 28.dp)
                        Spacer(Modifier.width(10.dp))
                        Column {
                            Text(m.name, color = colorFor(m.sender), fontSize = 11.sp, fontWeight = FontWeight.W800)
                            Text(m.text, color = Color.White, fontSize = 13.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
            }
        }

        // Loading / buffering / error overlays (also in PiP).
        LoadingLayer(app, ui, pip, if (canSwitch) ({ openSources(SourceFilter.All) }) else null)

        // Side room panel in landscape.
        if (!pip) AnimatedVisibility(
            chatOpen && fullscreen && room.active, Modifier.align(Alignment.CenterEnd).fillMaxHeight(),
            enter = slideInHorizontally(tween(320)) { it }, exit = slideOutHorizontally(tween(260)) { it },
        ) {
            Column(Modifier.width(360.dp).fillMaxHeight().background(Color(0xF0110E17)).padding(top = 14.dp)) {
                Row(Modifier.padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(room.name, style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    IconBtn("close", { chatOpen = false }, size = 34.dp, iconSize = 15.dp)
                }
                Spacer(Modifier.height(10.dp))
                RoomPanel(app, Modifier.weight(1f).imePadding(), dense = true)
            }
        }
    }

    when (sheet) {
        Sheet.Tracks -> TracksSheet(app, ui, settings, if (canSwitch) openSources else null) { sheet = null }
        Sheet.More -> MoreSheet(app, ui, settings, room, if (canSwitch) ({ openSources(SourceFilter.All) }) else null) { sheet = null }
        Sheet.Cast -> CastSheet(app, ui) { sheet = null }
        Sheet.Sources -> ui.selection?.let { sel ->
            val req = remember(sel.key, srcFilter) { SourceRequest(sel.videoId, episodeLabel(sel.videoId) ?: "", together = false, switching = true, filter = srcFilter) }
            SourcesSheet(app, ui.meta ?: sel.media, req) { sheet = null }
        }
        null -> Unit
    }
    @Suppress("UNUSED_EXPRESSION") density
}

@Composable
private fun SeekFlash(modifier: Modifier, show: Boolean, side: Int, amount: Int) {
    Box(modifier.fillMaxHeight(), contentAlignment = Alignment.Center) {
        AnimatedVisibility(show, enter = fadeIn(tween(120)) + scaleIn(initialScale = 0.7f), exit = fadeOut(tween(300))) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(84.dp).clip(CircleShape).background(Color(0x33FFFFFF)), contentAlignment = Alignment.Center) {
                    WxIcon(if (side < 0) "rewind" else "forward", size = 32.dp, tint = Color.White)
                }
                Spacer(Modifier.height(8.dp))
                Text((if (side < 0) "−" else "+") + "${amount}s", color = Color.White, fontWeight = FontWeight.W800, fontSize = 15.sp)
            }
        }
    }
}

private fun fmtSpeed(s: Float) = if (s % 1f == 0f) s.toInt().toString() else s.toString().trimEnd('0')

private fun currentBrightness(activity: Activity?): Float {
    val a = activity ?: return 0.5f
    val b = a.window.attributes.screenBrightness
    if (b >= 0f) return b
    return runCatching { SysSettings.System.getInt(a.contentResolver, SysSettings.System.SCREEN_BRIGHTNESS) / 255f }.getOrDefault(0.5f)
}

@Composable
private fun SeekBar(position: Long, duration: Long, buffered: Long, drag: Float?, onDrag: (Float) -> Unit, onRelease: (Float) -> Unit) {
    val frac = drag ?: if (duration > 0) (position.toFloat() / duration).coerceIn(0f, 1f) else 0f
    val bufFrac = if (duration > 0) (buffered.toFloat() / duration).coerceIn(0f, 1f) else 0f
    val thick by animateDpAsState(if (drag != null) 7.dp else 4.dp, spring(dampingRatio = 0.6f), label = "t")
    val thumb by animateDpAsState(if (drag != null) 9.dp else 6.5.dp, spring(dampingRatio = 0.5f), label = "th")
    var last by remember { mutableFloatStateOf(0f) }
    Canvas(
        Modifier.fillMaxWidth().height(30.dp)
            .pointerInput(duration) {
                detectTapGestures { o -> val f = (o.x / size.width).coerceIn(0f, 1f); onDrag(f); onRelease(f) }
            }
            .pointerInput(duration) {
                detectHorizontalDragGestures(
                    onDragStart = { o -> last = (o.x / size.width).coerceIn(0f, 1f); onDrag(last) },
                    onHorizontalDrag = { ch, dx -> ch.consume(); last = (last + dx / size.width).coerceIn(0f, 1f); onDrag(last) },
                    onDragEnd = { onRelease(last) },
                    onDragCancel = { onRelease(last) },
                )
            }
    ) {
        val h = thick.toPx()
        val y = size.height / 2 - h / 2
        val r = CornerRadius(h / 2, h / 2)
        drawRoundRect(Color(0x40FFFFFF), Offset(0f, y), Size(size.width, h), r)
        drawRoundRect(Color(0x66FFFFFF), Offset(0f, y), Size(size.width * bufFrac, h), r)
        drawRoundRect(Brush.horizontalGradient(listOf(Wx.primary, Wx.lavender)), Offset(0f, y), Size(size.width * frac, h), r)
        drawCircle(Color.White, thumb.toPx(), Offset(size.width * frac, size.height / 2))
    }
}

@Composable
private fun LoadingLayer(app: AppState, ui: PlayerUi, pip: Boolean, onSources: (() -> Unit)?) {
    val stats by (if (ui.isTorrent) Graph.torrent.stats else remember { kotlinx.coroutines.flow.MutableStateFlow(com.watchx.app.torrent.TorrentStats()) }).collectAsState()
    // Slow start or long stall: offer another source instead of waiting forever.
    var slowStart by remember(ui.generation) { mutableStateOf(false) }
    LaunchedEffect(ui.generation, ui.loading) { slowStart = false; if (ui.loading) { delay(15_000); slowStart = true } }
    var stalled by remember(ui.generation) { mutableStateOf(false) }
    LaunchedEffect(ui.generation, ui.buffering, ui.loading) { stalled = false; if (ui.buffering && !ui.loading) { delay(7_000); stalled = true } }
    AnimatedContent(
        targetState = when { ui.error != null -> 2; ui.loading -> 1; ui.buffering -> 3; else -> 0 },
        transitionSpec = { fadeIn(tween(300)) togetherWith fadeOut(tween(300)) },
        label = "load", modifier = Modifier.fillMaxSize(),
    ) { state ->
        when (state) {
            1 -> Box(Modifier.fillMaxSize().background(Color.Black), contentAlignment = Alignment.Center) {
                Img((ui.meta ?: ui.selection?.media)?.artUrls ?: emptyList(), Modifier.fillMaxSize().graphicsLayer { alpha = 0.28f })
                Box(Modifier.fillMaxSize().background(Brush.radialGradient(listOf(Color(0x660D0C10), Color(0xF20D0C10)))))
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(24.dp)) {
                    Spinner(if (pip) 30.dp else 52.dp)
                    if (!pip) {
                        Spacer(Modifier.height(18.dp))
                        Text(ui.phase, color = Color.White, fontWeight = FontWeight.W700, fontSize = 15.sp)
                        if (ui.isTorrent && (stats.peers > 0 || stats.downloadRate > 0)) {
                            Spacer(Modifier.height(10.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Tag("${stats.peers} pares", Wx.mint)
                                Tag(rate(stats.downloadRate), Wx.lavender)
                                if (stats.progress > 0) Tag("${(stats.progress * 100).roundToInt()}%", Wx.gold)
                            }
                        }
                        Spacer(Modifier.height(18.dp))
                        AnimatedVisibility(slowStart && onSources != null) {
                            Text(
                                if (ui.isTorrent && stats.peers < 3) "Poucos pares nesse torrent. Uma fonte com mais seeds ou direta abre mais rápido."
                                else "Está demorando. Você pode esperar ou trocar de fonte.",
                                color = Wx.muted, fontSize = 12.5.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                                modifier = Modifier.widthIn(max = 320.dp).padding(bottom = 12.dp),
                            )
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            WxButton("Cancelar", { app.back() }, style = BtnStyle.Glass, small = true)
                            if (slowStart && onSources != null) WxButton("Trocar fonte", onSources, style = BtnStyle.Secondary, small = true, icon = "layers")
                        }
                    }
                }
            }
            2 -> Box(Modifier.fillMaxSize().background(Color(0xF20D0C10)), contentAlignment = Alignment.Center) {
                if (!pip) IconBtn("back", { app.back() }, Modifier.align(Alignment.TopStart).padding(16.dp), size = 40.dp, iconSize = 19.dp, bg = Color(0x33FFFFFF), border = Color.Transparent, tint = Color.White)
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(24.dp).widthIn(max = 420.dp).verticalScroll(rememberScrollState())) {
                    if (!pip) {
                        Box(Modifier.size(56.dp).clip(RoundedCornerShape(18.dp)).background(Color(0x26F19AA8)), contentAlignment = Alignment.Center) { WxIcon("info", size = 26.dp, tint = Wx.danger) }
                        Spacer(Modifier.height(14.dp))
                        Text("Vamos tentar outra fonte?", color = Color.White, fontWeight = FontWeight.W800, fontSize = 18.sp)
                        Spacer(Modifier.height(6.dp))
                    }
                    Text(ui.error ?: "", color = Wx.muted, fontSize = 13.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                    if (!pip) {
                        Spacer(Modifier.height(16.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            WxButton("Tentar de novo", { app.player.retry() }, icon = "refresh", small = true)
                            if (onSources != null) WxButton("Outras fontes", onSources, style = BtnStyle.Secondary, small = true, icon = "layers")
                        }
                        if (ui.following) {
                            Spacer(Modifier.height(10.dp))
                            Text("Peça ao anfitrião para trocar a fonte da sala.", color = Wx.faint, fontSize = 12.sp)
                        }
                    }
                }
            }
            3 -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Spinner(if (pip) 26.dp else 46.dp)
                    if (!pip && stalled && onSources != null) {
                        Spacer(Modifier.height(16.dp))
                        Row(
                            Modifier.clip(RoundedCornerShape(50)).background(Color(0xE61B1724)).border(1.dp, Wx.line, RoundedCornerShape(50))
                                .pressable(onSources).padding(horizontal = 16.dp, vertical = 10.dp).testTag("stall-chip"),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            WxIcon("layers", size = 16.dp, tint = Wx.lavender)
                            Spacer(Modifier.width(8.dp))
                            Text("Travando? ", color = Wx.text, fontSize = 13.sp, fontWeight = FontWeight.W600)
                            Text("Trocar fonte", color = Wx.lavender, fontSize = 13.sp, fontWeight = FontWeight.W800)
                        }
                    }
                }
            }
            else -> Box(Modifier.fillMaxSize())
        }
    }
}

private fun rate(bps: Long): String = when {
    bps > 1_000_000 -> "%.1f MB/s".format(bps / 1e6)
    bps > 1_000 -> "${bps / 1000} KB/s"
    else -> "$bps B/s"
}

@Composable
fun Spinner(size: androidx.compose.ui.unit.Dp) {
    val t = rememberInfiniteTransition(label = "spin")
    val a by t.animateFloat(0f, 360f, infiniteRepeatable(tween(1100, easing = LinearEasing)), label = "a")
    val sweep by t.animateFloat(40f, 260f, infiniteRepeatable(tween(900), androidx.compose.animation.core.RepeatMode.Reverse), label = "s")
    Canvas(Modifier.size(size).graphicsLayer { rotationZ = a }) {
        val w = size.toPx() * 0.09f
        drawCircle(Color(0x22FFFFFF), this.size.minDimension / 2 - w, style = Stroke(w))
        drawArc(
            Brush.sweepGradient(listOf(Wx.primary, Wx.lavender, Wx.primary)), 0f, sweep, false,
            topLeft = Offset(w, w), size = Size(this.size.width - 2 * w, this.size.height - 2 * w), style = Stroke(w, cap = StrokeCap.Round),
        )
    }
}

@Composable
private fun TracksSheet(app: AppState, ui: PlayerUi, settings: Settings, onSources: ((SourceFilter) -> Unit)?, onDismiss: () -> Unit) {
    LaunchedEffect(ui.selection?.key) { if (!ui.subsSearched && !ui.subsSearching) app.findSubtitles() }
    val embedded = ui.subs.filter { it.detail == "Embutida" }
    val selectedFid = ui.subs.firstOrNull { it.selected }?.fid
    val families = remember(embedded, ui.addonSubs) {
        (embedded.map { com.watchx.app.core.SubtitleInfo.langFamily(it.lang) } + ui.addonSubs.map { it.family })
            .filter { it.isNotEmpty() }.distinct()
            .sortedWith(compareBy({ com.watchx.app.core.SubtitleInfo.familyOrder(it) }, { it }))
    }
    val pref = com.watchx.app.core.SubtitleInfo.langFamily(settings.subtitleLang)
    var lang by remember { mutableStateOf<String?>(null) }
    val shownLang = lang ?: if (pref in families) pref else "*"
    fun inLang(code: String?) = shownLang == "*" || com.watchx.app.core.SubtitleInfo.langFamily(code) == shownLang

    WxSheet("Áudio e legendas", onDismiss) {
        LazyColumn(Modifier.fillMaxWidth().heightIn560().testTag("tracks-sheet"), contentPadding = PaddingValues(bottom = 8.dp)) {
            item { SheetLabel("IDIOMA DO ÁUDIO") }
            item {
                if (ui.audio.isEmpty()) Text("Carregando faixas…", color = Wx.muted, fontSize = 13.sp)
                else FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    ui.audio.forEach { t -> WxChip(t.label + if (t.detail.isNotEmpty()) " · ${t.detail}" else "", t.selected || ui.audio.size == 1, { if (ui.audio.size > 1) app.player.selectTrack(t) }) }
                }
                if (ui.audio.size == 1) Text("Esse arquivo tem um só idioma de áudio.", color = Wx.faint, fontSize = 12.sp, modifier = Modifier.padding(top = 8.dp))
            }
            if (onSources != null) item {
                Spacer(Modifier.height(12.dp))
                OptionRow("globe", "Quer outro idioma?", "Procurar versões dubladas (PT-BR) em outras fontes", false, Modifier.testTag("dub-sources")) {
                    onSources(SourceFilter.Dub)
                }
            }
            item { SheetLabel("LEGENDAS") }
            item {
                androidx.compose.foundation.lazy.LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    item { WxChip("Todas", shownLang == "*", { lang = "*" }) }
                    items(families.size) { i ->
                        val f = families[i]
                        WxChip(com.watchx.app.core.SubtitleInfo.langLabel(f), shownLang == f, { lang = f })
                    }
                }
                Spacer(Modifier.height(10.dp))
            }
            item { OptionRow("close", "Desligada", null, ui.subsOff) { app.player.selectTrack(null) } }
            val emb = embedded.filter { inLang(it.lang) }
            items(emb.size) { i ->
                val t = emb[i]
                OptionRow("cc", t.label, "Embutida no vídeo", t.selected) { app.player.selectTrack(t) }
            }
            val add = ui.addonSubs.filter { inLang(it.lang) }
            items(add.size) { i ->
                val s = add[i]
                val on = selectedFid?.contains("addon:" + s.id) == true
                OptionRow(
                    "cc", s.label, s.name.ifBlank { "Complemento" }, on,
                    loading = ui.subLoading == s.id,
                ) { app.player.useSubtitle(s) }
            }
            if (ui.subsSearching) item {
                Row(Modifier.padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Spinner(20.dp)
                    Spacer(Modifier.width(10.dp))
                    Text("Buscando legendas no OpenSubtitles e nos complementos…", color = Wx.muted, fontSize = 13.sp)
                }
            } else if (emb.isEmpty() && add.isEmpty()) item {
                Text(
                    if (shownLang == "*") "Nenhuma legenda encontrada para esse vídeo." else "Nenhuma legenda em ${com.watchx.app.core.SubtitleInfo.langLabel(shownLang)}. Veja em Todas.",
                    color = Wx.muted, fontSize = 13.sp, modifier = Modifier.padding(vertical = 10.dp),
                )
            }
            item { SheetLabel("TAMANHO DA LEGENDA") }
            item {
                val scale = settings.subtitleScale
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(0.8f to "P", 1f to "M", 1.25f to "G", 1.5f to "GG").forEach { (v, l) ->
                        WxChip(l, abs(scale - v) < 0.01f, { app.store.settings { it.copy(subtitleScale = v) } })
                    }
                }
            }
        }
    }
}

@Composable
private fun OptionRow(icon: String, title: String, detail: String?, selected: Boolean, modifier: Modifier = Modifier, loading: Boolean = false, onClick: () -> Unit) {
    val shape = RoundedCornerShape(16.dp)
    Row(
        modifier.fillMaxWidth().padding(vertical = 4.dp).clip(shape)
            .background(if (selected) Wx.lavender.copy(alpha = 0.13f) else Wx.surface)
            .border(1.dp, if (selected) Wx.lavender.copy(alpha = 0.5f) else Wx.lineSoft, shape)
            .pressable(onClick, scaleDown = 0.98f).padding(horizontal = 14.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        WxIcon(icon, size = 17.dp, tint = if (selected) Wx.lavender else Wx.muted)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(title, color = Wx.text, fontWeight = FontWeight.W700, fontSize = 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (!detail.isNullOrBlank()) Text(detail, color = Wx.muted, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        when {
            loading -> Spinner(18.dp)
            selected -> WxIcon("check", size = 16.dp, tint = Wx.lavender)
        }
    }
}

@Composable
private fun MoreSheet(app: AppState, ui: PlayerUi, settings: Settings, room: RoomState, onSources: (() -> Unit)?, onDismiss: () -> Unit) {
    WxSheet("Ajustes do player", onDismiss) {
        LazyColumn(Modifier.fillMaxWidth().heightIn560(), contentPadding = PaddingValues(bottom = 8.dp)) {
            if (ui.mode == PlayMode.Exo && ui.video.size > 1) {
                item { SheetLabel("QUALIDADE") }
                item {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        WxChip("Automática", ui.video.none { it.selected } || ui.video.all { it.selected }, { app.player.autoQuality() })
                        ui.video.forEach { t -> WxChip(t.label, t.selected && !ui.video.all { it.selected }, { app.player.selectTrack(t) }) }
                    }
                }
            }
            if (ui.mode == PlayMode.Exo && !room.active && ui.casting == null) {
                item { SheetLabel("VELOCIDADE") }
                item {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf(0.5f, 0.75f, 1f, 1.25f, 1.5f, 1.75f, 2f).forEach { s -> WxChip("${fmtSpeed(s)}x", abs(ui.speed - s) < 0.01f, { app.player.setSpeed(s) }) }
                    }
                }
            }
            if (ui.mode == PlayMode.Exo) {
                item { SheetLabel("TELA") }
                item {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("Ajustar", "Preencher", "Esticar").forEachIndexed { i, l -> WxChip(l, settings.resizeMode == i, { app.store.settings { it.copy(resizeMode = i) } }) }
                    }
                }
            }
            item { SheetLabel("ASSISTIR JUNTO") }
            item {
                if (room.active) {
                    Text("Você está na sala ${room.name}.", color = Wx.muted, fontSize = 13.sp)
                    Spacer(Modifier.height(8.dp))
                    WxButton("Abrir a sala", { onDismiss(); app.navigate(Route.Main); app.goTab(com.watchx.app.ui.Tab.Rooms) }, style = BtnStyle.Secondary, icon = "users", small = true)
                } else {
                    WxButton("Criar sala com esse vídeo", { onDismiss(); app.createRoom("", true) }, icon = "users", small = true)
                }
            }
            if (onSources != null) {
                item { Spacer(Modifier.height(12.dp)) }
                item { WxButton("Trocar de fonte", onSources, style = BtnStyle.Ghost, icon = "layers", small = true) }
            }
        }
    }
}

private fun Modifier.heightIn560() = this.then(Modifier.heightIn(max = 560.dp))

@Composable
private fun SheetLabel(t: String) {
    Text(t, fontSize = 10.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.5.sp, color = Wx.faint, modifier = Modifier.padding(top = 16.dp, bottom = 10.dp))
}

@Composable
private fun SoloInfo(app: AppState, modifier: Modifier) {
    val ui by app.player.ui.collectAsState()
    val sel = ui.selection ?: return
    val meta = ui.meta ?: sel.media
    val next = app.nextEpisode()
    Column(modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(20.dp)) {
        Text(meta.name, style = MaterialTheme.typography.headlineMedium)
        val sub = listOfNotNull(episodeLabel(sel.videoId), meta.releaseInfo.ifEmpty { null }, sel.stream.quality.ifEmpty { null }, sel.stream.addonName.ifEmpty { null }).joinToString("  ·  ")
        if (sub.isNotEmpty()) { Spacer(Modifier.height(4.dp)); Text(sub, style = MaterialTheme.typography.bodyMedium, color = Wx.muted) }
        if (sel.stream.tags.isNotEmpty()) {
            Spacer(Modifier.height(10.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { sel.stream.tags.take(4).forEach { Tag(it) } }
        }
        Spacer(Modifier.height(18.dp))
        WxButton("Assistir junto com a turma", { app.createRoom("", true) }, icon = "users", modifier = Modifier.fillMaxWidth())
        if (next != null) {
            Spacer(Modifier.height(10.dp))
            WxButton("Próximo: ${next.label}", { app.playNextEpisode() }, icon = "next", style = BtnStyle.Secondary, modifier = Modifier.fillMaxWidth())
        }
        if (meta.description.isNotEmpty()) {
            Spacer(Modifier.height(18.dp))
            Text(meta.description, style = MaterialTheme.typography.bodyMedium, color = Wx.muted, maxLines = 6, overflow = TextOverflow.Ellipsis)
        }
        Spacer(Modifier.height(18.dp))
        Text("Dica: toque duas vezes nas laterais para pular, segure para 2x e deslize para ajustar brilho e volume em tela cheia.", style = MaterialTheme.typography.bodySmall, color = Wx.faint)
    }
}

@Composable
private fun CastingLayer(ui: PlayerUi, showLabel: Boolean, fullscreen: Boolean) {
    val t = rememberInfiniteTransition(label = "castRings")
    val phase by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2600, easing = LinearEasing)), label = "p")
    Box(Modifier.fillMaxSize().background(Color(0xFF0B0A0F)), contentAlignment = Alignment.Center) {
        Img((ui.meta ?: ui.selection?.media)?.artUrls ?: emptyList(), Modifier.fillMaxSize().graphicsLayer { alpha = 0.22f })
        Box(Modifier.fillMaxSize().background(Brush.radialGradient(listOf(Color(0x5515121C), Color(0xF00B0A0F)))))
        // Waves leaving the "TV", like a signal.
        Canvas(Modifier.fillMaxSize()) {
            val c = center
            val maxR = size.minDimension * 0.62f
            for (i in 0 until 3) {
                val f = (phase + i / 3f) % 1f
                drawCircle(Wx.lavender.copy(alpha = (1f - f) * 0.28f), radius = maxR * (0.18f + f * 0.82f), center = c, style = Stroke(width = (1.5f + 2.5f * (1f - f)) * density))
            }
        }
        AnimatedVisibility(showLabel, enter = fadeIn(tween(300)) + scaleIn(initialScale = 0.92f), exit = fadeOut(tween(200))) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Box(
                    Modifier.size(if (fullscreen) 68.dp else 52.dp).clip(RoundedCornerShape(22.dp))
                        .background(Brush.linearGradient(listOf(Wx.primary, Wx.lavender))),
                    contentAlignment = Alignment.Center,
                ) { WxIcon("cast", size = if (fullscreen) 30.dp else 24.dp, tint = Wx.onPrimary) }
                Spacer(Modifier.height(12.dp))
                Text(if (ui.castReady) "TRANSMITINDO PARA" else "CONECTANDO A", color = Wx.lavender, fontSize = 10.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.6.sp)
                Spacer(Modifier.height(2.dp))
                Text(ui.casting ?: "", color = Color.White, fontSize = if (fullscreen) 22.sp else 17.sp, fontWeight = FontWeight.W800, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

@Composable
private fun CastRadar(active: Boolean, size: androidx.compose.ui.unit.Dp) {
    val t = rememberInfiniteTransition(label = "radar")
    val phase by t.animateFloat(0f, 1f, infiniteRepeatable(tween(1800, easing = LinearEasing)), label = "p")
    Box(Modifier.size(size), contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize()) {
            if (active) for (i in 0 until 2) {
                val f = (phase + i / 2f) % 1f
                drawCircle(Wx.lavender.copy(alpha = (1f - f) * 0.5f), radius = this.size.minDimension / 2 * (0.45f + 0.55f * f), style = Stroke(2.dp.toPx()))
            }
        }
        Box(Modifier.size(size * 0.62f).clip(CircleShape).background(Wx.lavender.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) {
            WxIcon("cast", size = size * 0.3f, tint = Wx.lavender)
        }
    }
}

@Composable
private fun CastSheet(app: AppState, ui: PlayerUi, onDismiss: () -> Unit) {
    val cast = Graph.cast
    val devices by cast.devices.collectAsState()
    val scanning by cast.scanning.collectAsState()
    val conn by cast.conn.collectAsState()
    val scope = rememberCoroutineScope()
    val ctx = LocalContext.current
    DisposableEffect(Unit) {
        if (ui.mode != PlayMode.Youtube) cast.startScan()
        onDispose { cast.stopScan() }
    }
    WxSheet("Transmitir", onDismiss) {
        Column(Modifier.fillMaxWidth().heightIn560().verticalScroll(rememberScrollState())) {
            if (ui.mode == PlayMode.Youtube) {
                Text("Vídeos do YouTube são transmitidos pelo app do YouTube. Abra por lá e toque no ícone de transmitir.", color = Wx.muted, fontSize = 13.sp)
            } else {
                Text("Chromecast, Google TV e Smart TVs (DLNA) na mesma rede Wi-Fi que o seu celular.", color = Wx.muted, fontSize = 13.sp)
                Spacer(Modifier.height(16.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CastRadar(scanning, 46.dp)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            when {
                                scanning && devices.isEmpty() -> "Procurando aparelhos…"
                                devices.isEmpty() -> "Nenhum aparelho encontrado"
                                devices.size == 1 -> "1 aparelho encontrado"
                                else -> "${devices.size} aparelhos encontrados"
                            },
                            color = Wx.text, fontWeight = FontWeight.W800, fontSize = 15.sp,
                        )
                        Text(
                            if (scanning) "Deixe a TV ligada e no mesmo Wi-Fi." else "Não achou? Confira o Wi-Fi e procure de novo.",
                            color = Wx.faint, fontSize = 12.sp,
                        )
                    }
                    AnimatedVisibility(!scanning, enter = fadeIn() + scaleIn(), exit = fadeOut() + scaleOut()) {
                        IconBtn("refresh", { cast.startScan() }, size = 38.dp, iconSize = 17.dp)
                    }
                }
                Spacer(Modifier.height(14.dp))
                devices.forEachIndexed { i, d ->
                    val active = conn.device?.id == d.id
                    var shown by remember(d.id) { mutableStateOf(false) }
                    LaunchedEffect(d.id) { delay(40L * i); shown = true }
                    AnimatedVisibility(shown, enter = fadeIn(tween(260)) + slideInVertically(spring(dampingRatio = 0.8f)) { it / 2 }) {
                        CastDeviceRow(d, active, active && conn.connecting) { if (!active) cast.connect(d) }
                    }
                    Spacer(Modifier.height(8.dp))
                }
                AnimatedVisibility(conn.device != null || ui.casting != null) {
                    WxButton("Parar transmissão", { cast.disconnect() }, style = BtnStyle.Danger, icon = "close", modifier = Modifier.fillMaxWidth().padding(top = 6.dp))
                }
            }
            Spacer(Modifier.height(18.dp))
            Box(Modifier.fillMaxWidth().height(1.dp).background(Wx.lineSoft))
            Spacer(Modifier.height(14.dp))
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).pressable({
                    scope.launch {
                        runCatching { cast.handoffIntent() }
                            .onSuccess { intent ->
                                if (app.player.remote == null) app.player.pause()
                                runCatching { ctx.startActivity(intent) }.onFailure { app.toast("Nenhum app de vídeo encontrado.", com.watchx.app.ui.ToastKind.Error) }
                                onDismiss()
                            }
                            .onFailure { app.toast(it.message ?: "Não foi possível abrir em outro app.", com.watchx.app.ui.ToastKind.Error) }
                    }
                }, scaleDown = 0.98f).padding(vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(42.dp).clip(RoundedCornerShape(14.dp)).background(Wx.plum).border(1.dp, Wx.plumLine, RoundedCornerShape(14.dp)), contentAlignment = Alignment.Center) {
                    WxIcon("openext", size = 19.dp, tint = Wx.pink)
                }
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text("Abrir em outro app", color = Wx.text, fontWeight = FontWeight.W800, fontSize = 15.sp)
                    Text(if (ui.mode == PlayMode.Youtube) "App do YouTube, navegador…" else "Web Video Caster, VLC, MX Player…", color = Wx.muted, fontSize = 12.sp)
                }
                WxIcon("arrow", size = 17.dp, tint = Wx.faint)
            }
            if (ui.mode != PlayMode.Youtube) {
                Spacer(Modifier.height(12.dp))
                Text(
                    "Torrents e links protegidos passam pelo seu celular: mantenha o WatchX aberto em segundo plano. Alguns Chromecasts não abrem MKV/HEVC; se falhar, prefira uma fonte MP4 1080p.",
                    color = Wx.faint, fontSize = 11.5.sp, lineHeight = 16.sp,
                )
            }
        }
    }
}

@Composable
private fun CastDeviceRow(d: com.watchx.app.cast.CastDevice, active: Boolean, connecting: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    val bg by animateColorAsState(if (active) Wx.lavender.copy(alpha = 0.14f) else Wx.surface, tween(260), label = "bg")
    val line by animateColorAsState(if (active) Wx.lavender.copy(alpha = 0.55f) else Wx.line, tween(260), label = "line")
    Row(
        Modifier.fillMaxWidth().clip(shape).background(bg).border(1.dp, line, shape).pressable(onClick, scaleDown = 0.97f).padding(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(42.dp).clip(RoundedCornerShape(14.dp)).background(if (active) Wx.lavender else Color(0x14FFFFFF)), contentAlignment = Alignment.Center) {
            WxIcon(if (d.kind == com.watchx.app.cast.CastKind.Chromecast) "cast" else "tv", size = 20.dp, tint = if (active) Wx.onPrimary else Wx.text)
        }
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(d.name, color = Wx.text, fontWeight = FontWeight.W800, fontSize = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                if (d.kind == com.watchx.app.cast.CastKind.Chromecast) "Google Cast" else "${d.detail} · DLNA",
                color = Wx.muted, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        when {
            connecting -> Spinner(22.dp)
            active -> Box(Modifier.size(26.dp).clip(CircleShape).background(Wx.mint), contentAlignment = Alignment.Center) { WxIcon("check", size = 14.dp, tint = Wx.onPrimary) }
        }
    }
}

@Suppress("unused")
private val unusedOffset = IntOffset.Zero
