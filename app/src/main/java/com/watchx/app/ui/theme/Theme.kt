package com.watchx.app.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.watchx.app.R

/** WatchX palette (same tokens as the web club). */
object Wx {
    val bg = Color(0xFF0D0C10)
    val bgDeep = Color(0xFF09080C)
    val panel = Color(0xFF15121C)
    val surface = Color(0xFF1B1724)
    val raised = Color(0xFF241D30)
    val line = Color(0xFF2E2540)
    val lineSoft = Color(0x1FFFFFFF)
    val text = Color(0xFFF5F5FC)
    val muted = Color(0xFF9FA4BB)
    val faint = Color(0xFF6D6880)
    val primary = Color(0xFF9C74FF)
    val onPrimary = Color(0xFF170E29)
    val lavender = Color(0xFFC2B4FF)
    val violet = Color(0xFFB394FF)
    val mint = Color(0xFF8DDCC4)
    val pink = Color(0xFFF0B6C6)
    val gold = Color(0xFFE9CC91)
    val blue = Color(0xFF91BDFA)
    val danger = Color(0xFFF19AA8)
    val cream = Color(0xFFF3ECE6)
    val plum = Color(0xFF271F30)
    val plumLine = Color(0xFF493454)

    val primaryBrush = Brush.linearGradient(listOf(Color(0xFFB394FF), Color(0xFF9C74FF), Color(0xFF7F58F0)))
    val scrimBottom = Brush.verticalGradient(listOf(Color.Transparent, Color(0xB30D0C10), bg))

    fun parse(hex: String, fallback: Color = lavender): Color = runCatching {
        Color(android.graphics.Color.parseColor(hex))
    }.getOrDefault(fallback)
}

@OptIn(ExperimentalTextApi::class)
private fun manrope(w: Int) = Font(
    R.font.manrope,
    weight = FontWeight(w),
    variationSettings = FontVariation.Settings(FontVariation.weight(w)),
)

val Manrope = FontFamily(manrope(300), manrope(400), manrope(500), manrope(600), manrope(700), manrope(800))

private val base = TextStyle(fontFamily = Manrope, color = Wx.text)

val WxType = Typography(
    displayLarge = base.copy(fontSize = 44.sp, fontWeight = FontWeight.W800, letterSpacing = (-0.045).em, lineHeight = 46.sp),
    displayMedium = base.copy(fontSize = 34.sp, fontWeight = FontWeight.W800, letterSpacing = (-0.04).em, lineHeight = 38.sp),
    headlineLarge = base.copy(fontSize = 28.sp, fontWeight = FontWeight.W800, letterSpacing = (-0.035).em, lineHeight = 32.sp),
    displaySmall = base.copy(fontSize = 30.sp, fontWeight = FontWeight.W800, letterSpacing = (-0.04).em, lineHeight = 34.sp),
    headlineSmall = base.copy(fontSize = 20.sp, fontWeight = FontWeight.W800, letterSpacing = (-0.03).em, lineHeight = 25.sp),
    headlineMedium = base.copy(fontSize = 22.sp, fontWeight = FontWeight.W700, letterSpacing = (-0.03).em, lineHeight = 27.sp),
    titleLarge = base.copy(fontSize = 19.sp, fontWeight = FontWeight.W700, letterSpacing = (-0.02).em, lineHeight = 24.sp),
    titleMedium = base.copy(fontSize = 16.sp, fontWeight = FontWeight.W700, letterSpacing = (-0.01).em, lineHeight = 21.sp),
    titleSmall = base.copy(fontSize = 14.sp, fontWeight = FontWeight.W700, lineHeight = 19.sp),
    bodyLarge = base.copy(fontSize = 15.sp, fontWeight = FontWeight.W500, lineHeight = 23.sp),
    bodyMedium = base.copy(fontSize = 13.5.sp, fontWeight = FontWeight.W500, lineHeight = 21.sp),
    bodySmall = base.copy(fontSize = 12.sp, fontWeight = FontWeight.W500, lineHeight = 18.sp, color = Wx.muted),
    labelLarge = base.copy(fontSize = 14.sp, fontWeight = FontWeight.W700),
    labelMedium = base.copy(fontSize = 12.sp, fontWeight = FontWeight.W700),
    labelSmall = base.copy(fontSize = 10.sp, fontWeight = FontWeight.W800, letterSpacing = 0.16.em),
)

@Composable
fun WatchXTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Wx.primary,
            onPrimary = Wx.onPrimary,
            secondary = Wx.lavender,
            onSecondary = Wx.onPrimary,
            tertiary = Wx.mint,
            background = Wx.bg,
            onBackground = Wx.text,
            surface = Wx.panel,
            onSurface = Wx.text,
            surfaceVariant = Wx.surface,
            onSurfaceVariant = Wx.muted,
            surfaceContainer = Wx.panel,
            surfaceContainerHigh = Wx.surface,
            surfaceContainerHighest = Wx.raised,
            surfaceContainerLow = Wx.panel,
            outline = Wx.line,
            outlineVariant = Wx.line,
            error = Wx.danger,
        ),
        typography = WxType,
    ) {
        androidx.compose.runtime.CompositionLocalProvider(androidx.compose.material3.LocalContentColor provides Wx.text, content = content)
    }
}
