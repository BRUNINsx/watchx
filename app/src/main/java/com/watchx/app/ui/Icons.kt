package com.watchx.app.ui

import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Line icons drawn like the web WatchX set (24px grid, 1.65 stroke, round caps). */
object WxIcons {
    private val paths = mapOf(
        "cast" to "M2 8V6a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-6 M2 12a9 9 0 0 1 8 8 M2 16a5 5 0 0 1 4 4 M2 20h.01",
        "openext" to "M15 3h6v6 M10 14 21 3 M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6",
        "camera" to "M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3Z M15 13a3 3 0 1 1-6 0 3 3 0 0 1 6 0",
        "image" to "M3 5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2Z M9 10.5a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3 M21 15l-5-5L5 21",
        "home" to "m3 10 9-7 9 7v10a1 1 0 0 1-1 1h-5v-7H9v7H4a1 1 0 0 1-1-1Z",
        "search" to "m21 21-4.4-4.4 M19 10.5a8.5 8.5 0 1 1-17 0 8.5 8.5 0 0 1 17 0",
        "users" to "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 M16 3a4 4 0 0 1 0 8 M22 21v-2a4 4 0 0 0-3-3.87 M13 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0",
        "film" to "M4 3h16v18H4Z M4 8h16 M4 16h16 M8 3v18 M16 3v18",
        "youtube" to "M22 12s0-4-1-6-5-2-9-2-8 0-9 2-1 6-1 6 0 4 1 6 5 2 9 2 8 0 9-2 1-6 1-6 M10 8l6 4-6 4Z",
        "heart" to "M20.8 4.6a5.5 5.5 0 0 0-7.8 0L12 5.7l-1.1-1.1a5.5 5.5 0 0 0-7.8 7.8L12 21l8.8-8.6a5.5 5.5 0 0 0 0-7.8Z",
        "settings" to "M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1Z",
        "play" to "M7 4.5v15a1 1 0 0 0 1.5.86l12.5-7.5a1 1 0 0 0 0-1.72L8.5 3.64A1 1 0 0 0 7 4.5Z",
        "pause" to "M7 4h3.5v16H7Z M13.5 4H17v16h-3.5Z",
        "plus" to "M12 5v14 M5 12h14",
        "arrow" to "m9 5 7 7-7 7",
        "back" to "m15 5-7 7 7 7",
        "down" to "m5 9 7 7 7-7",
        "close" to "m6 6 12 12 M18 6 6 18",
        "check" to "m5 12 4 4L20 5",
        "link" to "M10 13a5 5 0 0 0 7 0l3-3a5 5 0 0 0-7-7l-2 2 M14 11a5 5 0 0 0-7 0l-3 3a5 5 0 0 0 7 7l2-2",
        "send" to "m22 2-7 20-4-9L2 9Z M22 2 11 13",
        "mic" to "M9 5a3 3 0 0 1 6 0v7a3 3 0 0 1-6 0Z M5 10v2a7 7 0 0 0 14 0v-2 M12 19v3 M8 22h8",
        "micoff" to "m2 2 20 20 M9 9v3a3 3 0 0 0 5 2.8 M15 9V5a3 3 0 0 0-5.6-1.5 M5 10v2a7 7 0 0 0 12 4.9 M19 12v-2 M12 19v3 M8 22h8",
        "headphones" to "M3 14v-3a9 9 0 0 1 18 0v3 M3 13h4v8H3Z M17 13h4v8h-4Z",
        "headoff" to "M3 14v-3a9 9 0 0 1 13.5-7.8 M21 11v3 M3 13h4v8H3Z M17 13h4v8h-4Z m2 2 20 20",
        "phoneoff" to "m3 3 18 18 M7 7l-3 4a15 15 0 0 0 9 9l3-3 M14 4l4 2 3 5-3 2 M2 12l4-2",
        "phone" to "M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3.1 19.5 19.5 0 0 1-6-6A19.8 19.8 0 0 1 2.1 4.2 2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1.9.4 1.8.7 2.7a2 2 0 0 1-.5 2.1L8 9.8a16 16 0 0 0 6 6l1.3-1.3a2 2 0 0 1 2.1-.4c.9.3 1.8.6 2.7.7a2 2 0 0 1 1.7 2Z",
        "vote" to "M5 3h14v18H5Z M8 8l1 1 2-2 M14 8h2 M8 15l1 1 2-2 M14 15h2",
        "queue" to "M4 6h16 M4 12h12 M4 18h7 M18 16v6 M15 19h6",
        "chat" to "M21 11a9 9 0 0 1-9 9H3l1.5-4A9 9 0 1 1 21 11 M8 10h8 M8 14h5",
        "copy" to "M8 8h13v13H8Z M16 4V2H2v14h2",
        "logout" to "M9 4H3v16h6 M9 12h12 M17 8l4 4-4 4",
        "download" to "M12 3v12 M7 10l5 5 5-5 M4 16v5h16v-5",
        "upload" to "M12 15V3 M7 8l5-5 5 5 M4 16v5h16v-5",
        "info" to "M12 16v-4 M12 8h.01 M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0",
        "trash" to "M3 6h18 M9 6V3h6v3 M5 6l1 15h12l1-15 M10 10v7 M14 10v7",
        "clock" to "M12 7v5l3 2 M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0",
        "globe" to "M2 12h20 M12 2a18 18 0 0 1 0 20 18 18 0 0 1 0-20 M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0",
        "spark" to "m12 3 2.5 6.5L21 12l-6.5 2.5L12 21l-2.5-6.5L3 12l6.5-2.5Z",
        "share" to "M12 16V2 M7 7l5-5 5 5 M5 11H3v11h18V11h-2",
        "refresh" to "M20 7v5h-5 M4 17v-5h5 M5.5 7a8 8 0 0 1 13-3L20 7 M4 17l1.5 3a8 8 0 0 0 13-3",
        "rewind" to "M11 19 4 12l7-7 M20 19l-7-7 7-7",
        "forward" to "m13 5 7 7-7 7 M4 5l7 7-7 7",
        "replay" to "M3 12a9 9 0 1 0 3-6.7L3 8 M3 3v5h5",
        "fwd" to "M21 12a9 9 0 1 1-3-6.7L21 8 M21 3v5h-5",
        "cc" to "M3 5.5h18v13H3Z M10.6 10.3a2.2 2.2 0 1 0 0 3.4 M17 10.3a2.2 2.2 0 1 0 0 3.4",
        "audio" to "M4 9v6h4l5 4V5L8 9Z M16 9a3 3 0 0 1 0 6 M19 6a7 7 0 0 1 0 12",
        "mute" to "M4 9v6h4l5 4V5L8 9Z m16 9 6 6 M22 9l-6 6",
        "sun" to "M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8 M12 2v2 M12 20v2 M4.9 4.9l1.4 1.4 M17.7 17.7l1.4 1.4 M2 12h2 M20 12h2 M4.9 19.1l1.4-1.4 M17.7 6.3l1.4-1.4",
        "pip" to "M3 5h18v14H3Z M12 12h7v5h-7Z",
        "lock" to "M5 11h14v10H5Z M8 11V7a4 4 0 0 1 8 0v4",
        "unlock" to "M5 11h14v10H5Z M8 11V7a4 4 0 0 1 7.8-1.3",
        "speed" to "M12 14l4-4 M3.3 18a10 10 0 1 1 17.4 0",
        "aspect" to "M3 6h18v12H3Z M7 11V9h3 M17 13v2h-3",
        "next" to "M5 5l10 7-10 7Z M19 5v14",
        "crown" to "M3 19h18 M4 8l4.5 4 3.5-6 3.5 6L20 8l-2 9H6Z",
        "expand" to "M4 9V4h5 M20 9V4h-5 M4 15v5h5 M20 15v5h-5",
        "shrink" to "M9 4v5H4 M15 4v5h5 M9 20v-5H4 M15 20v-5h5",
        "layers" to "m12 3 9 5-9 5-9-5Z M3 13l9 5 9-5",
        "magnet" to "M5 4h4v7a3 3 0 0 0 6 0V4h4v7a7 7 0 0 1-14 0Z M5 8h4 M15 8h4",
        "tv" to "M3 6h18v12H3Z M8 21h8 M9 2l3 4 3-4",
        "edit" to "M4 20h4L19 9l-4-4L4 16Z M13.5 6.5l4 4",
        "grid" to "M4 4h7v7H4Z M13 4h7v7h-7Z M4 13h7v7H4Z M13 13h7v7h-7Z",
        "filter" to "M4 5h16 M7 12h10 M10 19h4",
        "puzzle" to "M10 3a2 2 0 0 1 4 0v2h4a1 1 0 0 1 1 1v4h-2a2 2 0 0 0 0 4h2v4a1 1 0 0 1-1 1h-4v-2a2 2 0 0 0-4 0v2H6a1 1 0 0 1-1-1v-4h2a2 2 0 0 0 0-4H5V6a1 1 0 0 1 1-1h4Z",
        "server" to "M3 4h18v7H3Z M3 13h18v7H3Z M7 7.5h.01 M7 16.5h.01",
        "user" to "M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2 M16 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0",
        "speaker" to "M6 2h12v20H6Z M12 18a3 3 0 1 0 0-6 3 3 0 0 0 0 6 M12 6h.01",
        "bolt" to "M13 2 4 14h7l-1 8 9-12h-7Z",
        "eye" to "M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12 M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6",
        "more" to "M12 5h.01 M12 12h.01 M12 19h.01",
        "star" to "m12 2.8 2.8 5.8 6.3.9-4.6 4.4 1.1 6.3L12 17.3l-5.6 2.9 1.1-6.3L2.9 9.5l6.3-.9Z",
    )
    private val filled = setOf("play", "pause", "star")
    private val cache = HashMap<String, ImageVector>()

    fun get(name: String): ImageVector = cache.getOrPut(name) {
        val d = paths[name] ?: paths.getValue("spark")
        val fill = name in filled
        ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f).addPath(
            pathData = PathParser().parsePathString(d).toNodes(),
            fill = if (fill) SolidColor(Color.White) else null,
            stroke = if (fill) null else SolidColor(Color.White),
            strokeLineWidth = 1.75f,
            strokeLineCap = StrokeCap.Round,
            strokeLineJoin = StrokeJoin.Round,
        ).build()
    }
}

@Composable
fun WxIcon(name: String, modifier: Modifier = Modifier, size: Dp = 22.dp, tint: Color = Color.Unspecified) {
    Icon(WxIcons.get(name), contentDescription = null, modifier = modifier.size(size), tint = if (tint == Color.Unspecified) androidx.compose.material3.LocalContentColor.current else tint)
}
