package com.watchx.app.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.isSpecified
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.hypot
import kotlin.math.pow
import kotlin.math.sin

// The WatchX icon, split into its parts (viewport 230, drawn with a -17/-6 offset).
private const val HEAD = "M39 164 C36 139 49 90 62 65 C68 51 80 47 92 58 L124 90 C131 97 139 97 146 90 L180 56 C192 47 205 51 211 65 C224 99 231 140 229 165 C239 173 249 183 244 191 C240 198 226 197 217 197 C195 219 168 227 135 227 C101 227 73 219 51 198 C34 199 17 198 18 187 C19 179 27 171 39 164 Z M76 137 C86 125 99 121 111 126 C121 130 125 136 136 136 C148 136 154 128 165 126 C180 121 192 126 201 140 C211 155 214 172 203 186 C190 202 163 204 136 204 C108 204 84 201 72 188 C59 174 62 152 76 137 Z"
private const val EYE = "M112 163 C112 176 107 184 100 184 C93 184 88 176 88 163 C88 150 93 142 100 142 C107 142 112 150 112 163 Z"
private const val PLAY = "M158 146 C153 142 148 145 148 151 L148 176 C148 181 152 184 157 181 L174 169 C179 166 179 161 174 158 Z"
private const val STAR = "M136 7 C134 25 131 29 116 32 C131 35 134 39 136 57 C138 39 141 35 156 32 C141 29 138 25 136 7 Z"

private val STAR_C = Offset(136f, 32f)
private val HEAD_C = Offset(135f, 150f)
private val HEAD_BASE = Offset(135f, 212f)
private val EYE_C = Offset(100f, 163f)
private val PLAY_C = Offset(162f, 163f)

// Timeline (ms).
private const val EXIT = 2050f
private const val END = 2650f
private const val X_LAND = 1560f

private fun seg(t: Float, a: Float, b: Float) = ((t - a) / (b - a)).coerceIn(0f, 1f)
private fun outCubic(x: Float) = 1f - (1f - x).pow(3)
private fun inCubic(x: Float) = x * x * x
private fun inOutCubic(x: Float) = if (x < 0.5f) 4f * x * x * x else 1f - (-2f * x + 2f).pow(3) / 2f
private fun outBack(x: Float, s: Float = 1.9f) = if (x <= 0f) 0f else 1f + (s + 1f) * (x - 1f).pow(3) + s * (x - 1f).pow(2)
private fun bell(x: Float) = sin(PI.toFloat() * x)

/**
 * Opening animation built from the app icon: the sparkle spins in and drips a drop of
 * lavender that splashes into the head, the eyes open (the play eye spins and pulses),
 * "WatchX" rises letter by letter and the screen opens through the play eye.
 */
@Composable
fun IntroOverlay(onDone: () -> Unit) {
    val time = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current
    val density = LocalDensity.current
    var hole by remember { mutableStateOf(Offset.Unspecified) }
    var skipping by remember { mutableStateOf(false) }

    val head = remember { PathParser().parsePathString(HEAD).toPath().apply { fillType = PathFillType.EvenOdd } }
    val eye = remember { PathParser().parsePathString(EYE).toPath() }
    val play = remember { PathParser().parsePathString(PLAY).toPath() }
    val star = remember { PathParser().parsePathString(STAR).toPath() }

    LaunchedEffect(Unit) {
        time.animateTo(END, tween(END.toInt(), easing = LinearEasing))
        onDone()
    }
    LaunchedEffect(Unit) {
        snapshotFlow { time.value >= X_LAND }.first { it }
        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
    }

    val t = time.value
    val exit = inOutCubic(seg(t, EXIT, END))

    Box(
        Modifier.fillMaxSize()
            .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }
            .drawWithContent {
                drawContent()
                if (exit > 0f && hole.isSpecified) {
                    val far = hypot(size.width, size.height)
                    drawCircle(Color.Black, radius = far * exit, center = hole, blendMode = BlendMode.Clear)
                }
            }
            .drawBehind {
                drawRect(Wx.bg)
                val g = outCubic(seg(t, 200f, 1300f))
                if (g > 0f) drawRect(
                    Brush.radialGradient(
                        listOf(Color(0xFF2A1F3D).copy(alpha = g), Color.Transparent),
                        center = Offset(size.width / 2, size.height * 0.42f), radius = size.maxDimension * 0.62f,
                    )
                )
            }
            .pointerInput(Unit) {
                detectTapGestures {
                    if (skipping || time.value >= EXIT) return@detectTapGestures
                    skipping = true
                    scope.launch {
                        val left = END - time.value
                        time.animateTo(END, tween((left * 0.3f).toInt().coerceAtLeast(260), easing = LinearEasing))
                        onDone()
                    }
                }
            },
        contentAlignment = Alignment.Center,
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier.graphicsLayer {
                val s = 1f + 0.18f * exit
                scaleX = s; scaleY = s
                alpha = 1f - seg(t, EXIT + 80f, END - 120f)
            },
        ) {
            Canvas(
                Modifier.size(136.dp).onGloballyPositioned { c ->
                    val b: Rect = c.boundsInRoot()
                    val k = b.width / 230f
                    hole = Offset(b.left + (PLAY_C.x - 17f) * k, b.top + (PLAY_C.y - 6f) * k)
                }
            ) {
                val k = size.width / 230f
                withTransform({ scale(k, k, Offset.Zero); translate(-17f, -6f) }) {
                    // Halo.
                    val halo = outCubic(seg(t, 500f, 1300f))
                    if (halo > 0f) drawCircle(
                        Brush.radialGradient(listOf(Wx.primary.copy(alpha = 0.34f * halo), Color.Transparent), center = HEAD_C, radius = 170f),
                        radius = 170f, center = HEAD_C,
                    )

                    // 1. Sparkle spins in, twinkles at the end.
                    val sIn = seg(t, 0f, 460f)
                    val tw = seg(t, 1650f, 2050f)
                    if (sIn > 0f) {
                        val flash = bell(seg(t, 120f, 620f))
                        drawCircle(
                            Brush.radialGradient(listOf(Wx.lavender.copy(alpha = 0.55f * flash), Color.Transparent), center = STAR_C, radius = 60f),
                            radius = 60f, center = STAR_C,
                        )
                        rotate(-150f * (1f - outCubic(sIn)) + 90f * outCubic(tw), STAR_C) {
                            scale(outBack(sIn) * (1f + 0.32f * bell(tw)), STAR_C) { drawPath(star, Wx.lavender) }
                        }
                    }

                    // 2. A drop falls from the sparkle and splashes where the head will be.
                    val fall = seg(t, 300f, 660f)
                    val land = seg(t, 660f, 760f)
                    if (fall > 0f && land < 1f) {
                        val y = 46f + (HEAD_C.y - 46f) * inCubic(fall)
                        val r = 7f + 6f * fall
                        val sx = 1f - 0.25f * fall * (1f - land) + 0.9f * land
                        val sy = 1f + 0.5f * fall * (1f - land) - 0.6f * land
                        drawOval(
                            Wx.primary.copy(alpha = 1f - land),
                            topLeft = Offset(HEAD_C.x - r * sx, y - r * sy),
                            size = androidx.compose.ui.geometry.Size(2 * r * sx, 2 * r * sy),
                        )
                    }

                    // 3. The splash opens into the head (circular reveal + squash and stretch).
                    val rv = outCubic(seg(t, 650f, 1150f))
                    if (rv > 0f) {
                        val b = seg(t, 650f, 1350f)
                        val sy = 1f + 0.10f * bell(b) * (1f - b) - 0.06f * bell(seg(t, 650f, 820f))
                        val sx = 1f - 0.05f * bell(b) * (1f - b) + 0.05f * bell(seg(t, 650f, 820f))
                        val clip = Path().apply { addOval(Rect(HEAD_C, 132f * rv)) }
                        clipPath(clip) {
                            scale(sx, sy, HEAD_BASE) { drawPath(head, Wx.primary) }
                        }
                        // Ripple of the splash.
                        val sp = seg(t, 660f, 1150f)
                        if (sp in 0.001f..0.999f) drawCircle(Wx.lavender.copy(alpha = 0.45f * (1f - sp)), radius = 132f * outCubic(sp) + 8f, center = HEAD_C, style = Stroke(5f * (1f - sp) + 1f))
                    }

                    // 4. Left eye opens, then blinks.
                    val e = seg(t, 980f, 1300f)
                    if (e > 0f) {
                        val blink = 1f - 0.92f * bell(seg(t, 1760f, 1940f))
                        scale(0.6f + 0.4f * outBack(e), outBack(e, 2.4f) * blink, EYE_C) { drawPath(eye, Wx.primary) }
                    }

                    // 5. The play eye spins in and "presses play": a ring pulses out of it.
                    val p = seg(t, 1080f, 1440f)
                    if (p > 0f) {
                        rotate(-140f * (1f - outCubic(p)), PLAY_C) {
                            scale(outBack(p, 2.2f) * (1f - 0.12f * bell(seg(t, 1420f, 1580f))), PLAY_C) { drawPath(play, Wx.primary) }
                        }
                    }
                    for (i in 0..1) {
                        val rg = seg(t, 1420f + i * 170f, 1980f + i * 170f)
                        if (rg in 0.001f..0.999f) drawCircle(
                            Wx.lavender.copy(alpha = 0.7f * (1f - rg)), radius = 16f + 78f * outCubic(rg), center = PLAY_C,
                            style = Stroke(5f * (1f - rg) + 1.2f),
                        )
                    }
                }
            }
            Spacer(Modifier.height(18.dp))
            Row {
                val word = "WatchX"
                word.forEachIndexed { i, ch ->
                    val isX = i == word.lastIndex
                    val start = if (isX) 1330f else 1120f + i * 55f
                    val q = seg(t, start, start + if (isX) 260f else 420f)
                    val glow = if (isX) bell(seg(t, X_LAND - 40f, X_LAND + 520f)) else 0f
                    Text(
                        ch.toString(),
                        style = androidx.compose.material3.MaterialTheme.typography.displaySmall.copy(
                            fontSize = 40.sp, fontWeight = FontWeight.W800, letterSpacing = (-0.8).sp,
                            color = if (isX) Wx.lavender else Wx.text,
                            shadow = if (glow > 0f) Shadow(Wx.primary.copy(alpha = glow), blurRadius = 38f * glow) else null,
                        ),
                        modifier = Modifier.graphicsLayer {
                            alpha = outCubic(q)
                            if (isX) {
                                val s = 2.4f - 1.4f * outBack(q, 1.4f)
                                scaleX = s; scaleY = s
                                rotationZ = -24f * (1f - outCubic(q))
                            } else {
                                translationY = with(density) { 26.dp.toPx() } * (1f - outBack(q, 1.6f))
                                transformOrigin = androidx.compose.ui.graphics.TransformOrigin(0.5f, 1f)
                                scaleY = 0.35f + 0.65f * outBack(q, 2.2f)
                                scaleX = 1.15f - 0.15f * outCubic(q)
                            }
                        },
                    )
                }
            }
        }
    }
}

