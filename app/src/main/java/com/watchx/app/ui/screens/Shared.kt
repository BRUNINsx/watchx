package com.watchx.app.ui.screens

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.R
import com.watchx.app.ui.AppState
import com.watchx.app.ui.Avatar
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.Route
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.pressable
import com.watchx.app.ui.theme.Wx
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

@Composable
fun Logo(size: Dp = 32.dp, modifier: Modifier = Modifier) {
    Image(painterResource(R.drawable.ic_logo), null, modifier.size(size))
}

@Composable
fun Wordmark(size: Float = 22f) {
    Text(
        buildAnnotatedString {
            append("Watch")
            withStyle(SpanStyle(color = Wx.lavender)) { append("X") }
        },
        fontSize = size.sp, fontWeight = FontWeight.W800, color = Wx.text, letterSpacing = (-0.6).sp,
    )
}

/** Top bar used on main tabs: brand + settings + profile avatar. */
@Composable
fun TopBar(app: AppState, inset: Dp = 20.dp) {
    val p = app.profile
    Row(
        Modifier.fillMaxWidth().statusBarsPadding().padding(start = inset, end = (inset - 4.dp).coerceAtLeast(0.dp), top = 8.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(Modifier.pressable({ app.goTab(com.watchx.app.ui.Tab.Home) }), verticalAlignment = Alignment.CenterVertically) {
            Logo(30.dp)
            Spacer(Modifier.width(8.dp))
            Wordmark()
        }
        Spacer(Modifier.weight(1f))
        IconBtn("settings", { app.navigate(Route.Settings) }, size = 40.dp, iconSize = 19.dp, bg = Color.Transparent, border = Color.Transparent, tint = Wx.muted)
        Spacer(Modifier.width(6.dp))
        if (p != null) Box(Modifier.pressable({ app.navigate(Route.Profiles) })) { Avatar(p.name, Wx.parse(p.color), 38.dp, photo = p.photo) }
    }
}

/** Friends orbiting the WatchX mascot: the visual language of rooms. */
@Composable
fun Orbit(modifier: Modifier = Modifier, names: List<Pair<String, Color>> = listOf("BX" to Wx.lavender, "AM" to Wx.mint, "VI" to Wx.pink), bubble: String = "Essa cena! ✦") {
    val t = rememberInfiniteTransition(label = "orbit")
    val angle by t.animateFloat(0f, 360f, infiniteRepeatable(tween(26000, easing = LinearEasing)), label = "a")
    val bob by t.animateFloat(-5f, 5f, infiniteRepeatable(tween(2200), RepeatMode.Reverse), label = "b")
    BoxWithConstraints(modifier.fillMaxWidth().aspectRatio(1.25f), contentAlignment = Alignment.Center) {
        val mh = maxHeight
        val r1 = mh * 0.42f
        val r2 = mh * 0.25f
        Canvas(Modifier.fillMaxSize()) {
            val c = Offset(size.width / 2, size.height / 2)
            drawCircle(Color(0x22C2B4FF), r1.toPx(), c, style = Stroke(1.2f, pathEffect = PathEffect.dashPathEffect(floatArrayOf(6f, 9f))))
            drawCircle(Color(0x18FFFFFF), r2.toPx(), c, style = Stroke(1.2f))
        }
        Box(
            Modifier.size(mh * 0.3f).offset(y = bob.dp).clip(RoundedCornerShape(26.dp)).background(Wx.cream),
            contentAlignment = Alignment.Center,
        ) { Logo(mh * 0.19f) }
        names.forEachIndexed { i, (n, c) ->
            val a = Math.toRadians((angle + i * 120.0) % 360)
            val rp = with(androidx.compose.ui.platform.LocalDensity.current) { r1.toPx() }
            Box(Modifier.offset { IntOffset((cos(a) * rp).roundToInt(), (sin(a) * rp).roundToInt()) }) {
                Box(Modifier.clip(RoundedCornerShape(15.dp)).background(Color(0xFF1A1622)).border(1.dp, c.copy(alpha = 0.35f), RoundedCornerShape(15.dp)).padding(2.dp)) {
                    Avatar(n, c, 40.dp)
                }
            }
        }
        Row(
            Modifier.align(Alignment.TopEnd).padding(top = mh * 0.22f, end = 6.dp).offset(y = (-bob).dp)
                .clip(RoundedCornerShape(16.dp)).background(Wx.plum).border(1.dp, Wx.plumLine, RoundedCornerShape(16.dp))
                .padding(horizontal = 10.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            WxIcon("chat", size = 13.dp, tint = Wx.lavender)
            Spacer(Modifier.width(6.dp))
            Text(bubble, fontSize = 11.sp, color = Color(0xFFEADBF8), fontWeight = FontWeight.W700)
        }
    }
}

@Composable
fun ScreenTitle(eyebrow: String, title: String, subtitle: String? = null, dot: Boolean = true, hPad: Dp = 20.dp) {
    Column(Modifier.fillMaxWidth().padding(horizontal = hPad, vertical = 10.dp)) {
        com.watchx.app.ui.Eyebrow(eyebrow)
        Spacer(Modifier.height(6.dp))
        Text(
            buildAnnotatedString {
                append(title)
                if (dot) withStyle(SpanStyle(color = Wx.lavender)) { append(".") }
            },
            style = MaterialTheme.typography.displayMedium,
        )
        if (subtitle != null) {
            Spacer(Modifier.height(8.dp))
            Text(subtitle, style = MaterialTheme.typography.bodyLarge, color = Wx.muted)
        }
    }
}

fun episodeLabel(videoId: String): String? {
    val m = Regex(":(\\d+):(\\d+)$").find(videoId) ?: return null
    return "T${m.groupValues[1]} · E${m.groupValues[2]}"
}

fun fmtTime(ms: Long): String {
    val t = (ms / 1000).coerceAtLeast(0)
    val h = t / 3600
    val m = (t / 60) % 60
    val s = t % 60
    return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%d:%02d".format(m, s)
}

fun remaining(pos: Double, dur: Double): String {
    val left = ((dur - pos) / 60000).toInt().coerceAtLeast(1)
    return if (left >= 60) "faltam ${left / 60}h ${left % 60}min" else "faltam $left min"
}

@Composable
fun Pill(text: String, color: Color = Wx.lavender, icon: String? = null) {
    Row(
        Modifier.clip(RoundedCornerShape(50)).background(color.copy(alpha = 0.12f)).border(1.dp, color.copy(alpha = 0.25f), RoundedCornerShape(50)).padding(horizontal = 10.dp, vertical = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        if (icon != null) WxIcon(icon, size = 12.dp, tint = color)
        Text(text, color = color, fontSize = 11.sp, fontWeight = FontWeight.W800, maxLines = 1)
    }
}

fun Modifier.fadeEdge() = this.graphicsLayer { }
