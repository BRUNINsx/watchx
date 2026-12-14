package com.watchx.app.ui

import androidx.compose.animation.AnimatedVisibilityScope
import androidx.compose.animation.SharedTransitionScope
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import coil3.request.ImageRequest
import coil3.request.crossfade
import com.watchx.app.core.Meta
import com.watchx.app.ui.theme.Wx

val LocalShared = compositionLocalOf<SharedTransitionScope?> { null }
val LocalRouteScope = compositionLocalOf<AnimatedVisibilityScope?> { null }

/** Spring press feedback used on every tappable surface. */
fun Modifier.pressable(onClick: () -> Unit, enabled: Boolean = true, scaleDown: Float = 0.95f): Modifier = composed {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) scaleDown else 1f, spring(dampingRatio = 0.55f, stiffness = Spring.StiffnessMediumLow), label = "press")
    this
        .graphicsLayer { scaleX = scale; scaleY = scale }
        .clickable(interactionSource = source, indication = null, enabled = enabled, onClick = onClick)
}

fun Modifier.shimmer(shape: Shape = RoundedCornerShape(14.dp)): Modifier = composed {
    val t = rememberInfiniteTransition(label = "shimmer")
    val x by t.animateFloat(-1f, 2f, infiniteRepeatable(tween(1300)), label = "x")
    this.clip(shape).drawWithContent {
        drawRect(Wx.surface)
        val w = size.width
        drawRect(
            Brush.linearGradient(
                listOf(Color.Transparent, Color(0x22FFFFFF), Color.Transparent),
                start = Offset(w * x - w * 0.6f, 0f), end = Offset(w * x, size.height),
            )
        )
    }
}

enum class BtnStyle { Primary, Secondary, Glass, Ghost, Danger, Cream }

@Composable
fun WxButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    icon: String? = null,
    style: BtnStyle = BtnStyle.Primary,
    small: Boolean = false,
    loading: Boolean = false,
    enabled: Boolean = true,
) {
    val (bg, fg, border) = when (style) {
        BtnStyle.Primary -> Triple(Wx.primary, Wx.onPrimary, Color(0x3DB998FF))
        BtnStyle.Secondary -> Triple(Wx.plum, Color(0xFFEADBF8), Wx.plumLine)
        BtnStyle.Glass -> Triple(Color(0x1FFFFFFF), Color.White, Color(0x33FFFFFF))
        BtnStyle.Ghost -> Triple(Color.Transparent, Wx.lavender, Color.Transparent)
        BtnStyle.Danger -> Triple(Color(0x26F19AA8), Wx.danger, Color(0x40F19AA8))
        BtnStyle.Cream -> Triple(Wx.cream, Wx.onPrimary, Color.Transparent)
    }
    val alpha by animateFloatAsState(if (enabled) 1f else 0.45f, label = "a")
    Row(
        modifier = modifier
            .graphicsLayer { this.alpha = alpha }
            .heightIn(min = if (small) 38.dp else 50.dp)
            .clip(RoundedCornerShape(if (small) 19.dp else 25.dp))
            .background(bg)
            .border(1.dp, border, RoundedCornerShape(if (small) 19.dp else 25.dp))
            .pressable(onClick, enabled = enabled && !loading)
            .padding(horizontal = if (small) 14.dp else 22.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
    ) {
        CompositionLocalProvider(LocalContentColor provides fg) {
            if (loading) CircularProgressIndicator(Modifier.size(18.dp), color = fg, strokeWidth = 2.dp)
            else if (icon != null) WxIcon(icon, size = if (small) 16.dp else 19.dp)
            if ((icon != null || loading) && text.isNotEmpty()) Spacer(Modifier.width(8.dp))
            if (text.isNotEmpty()) Text(text, style = if (small) MaterialTheme.typography.labelMedium else MaterialTheme.typography.labelLarge, color = fg, fontWeight = FontWeight.W800, maxLines = 1)
        }
    }
}

@Composable
fun IconBtn(icon: String, onClick: () -> Unit, modifier: Modifier = Modifier, size: Dp = 44.dp, iconSize: Dp = 20.dp, bg: Color = Color(0x14FFFFFF), tint: Color = Wx.text, border: Color = Color(0x1AFFFFFF)) {
    Box(
        modifier
            .size(size)
            .clip(CircleShape)
            .background(bg)
            .border(1.dp, border, CircleShape)
            .pressable(onClick, scaleDown = 0.88f),
        contentAlignment = Alignment.Center,
    ) { WxIcon(icon, size = iconSize, tint = tint) }
}

@Composable
fun WxChip(text: String, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier, icon: String? = null) {
    val bg by animateColorAsState(if (selected) Wx.lavender else Wx.surface, tween(220), label = "bg")
    val fg by animateColorAsState(if (selected) Wx.onPrimary else Wx.muted, tween(220), label = "fg")
    Row(
        modifier
            .clip(RoundedCornerShape(50))
            .background(bg)
            .border(1.dp, if (selected) Color.Transparent else Wx.line, RoundedCornerShape(50))
            .pressable(onClick)
            .padding(horizontal = 15.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) { WxIcon(icon, size = 15.dp, tint = fg); Spacer(Modifier.width(6.dp)) }
        Text(text, color = fg, style = MaterialTheme.typography.labelMedium, maxLines = 1)
    }
}

@Composable
fun Tag(text: String, color: Color = Wx.lavender, modifier: Modifier = Modifier) {
    Text(
        text, color = color, fontSize = 10.5.sp, fontWeight = FontWeight.W800,
        modifier = modifier
            .clip(RoundedCornerShape(7.dp))
            .background(color.copy(alpha = 0.13f))
            .padding(horizontal = 7.dp, vertical = 3.dp),
        maxLines = 1,
    )
}

@Composable
fun Avatar(name: String, color: Color, size: Dp = 40.dp, speaking: Boolean = false, modifier: Modifier = Modifier, photo: String? = null) {
    val ring by animateFloatAsState(if (speaking) 1f else 0f, tween(180), label = "ring")
    Box(
        modifier
            .size(size)
            .border(2.5.dp, Wx.mint.copy(alpha = ring), RoundedCornerShape(size * 0.34f))
            .padding(if (speaking) 3.dp else 0.dp)
            .clip(RoundedCornerShape(size * 0.3f))
            .background(color.copy(alpha = 0.14f)),
        contentAlignment = Alignment.Center,
    ) {
        Text(name.trim().take(2).uppercase(), color = color, fontWeight = FontWeight.W800, fontSize = (size.value * 0.34f).sp)
        val bmp = rememberLocalImage(photo)
        if (bmp != null) {
            androidx.compose.foundation.Image(bmp, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        }
    }
}

@Composable
fun Eyebrow(text: String, color: Color = Wx.lavender, modifier: Modifier = Modifier) {
    Text(text.uppercase(), color = color, style = MaterialTheme.typography.labelSmall, modifier = modifier, maxLines = 1)
}

@Composable
fun SectionHeader(title: String, eyebrow: String? = null, modifier: Modifier = Modifier, action: String? = null, onAction: () -> Unit = {}) {
    Row(modifier.fillMaxWidth().padding(horizontal = 20.dp), verticalAlignment = Alignment.Bottom) {
        Column(Modifier.weight(1f)) {
            if (eyebrow != null) { Eyebrow(eyebrow); Spacer(Modifier.height(3.dp)) }
            Text(title, style = MaterialTheme.typography.headlineMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (action != null) {
            Row(Modifier.pressable(onAction).padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(action, color = Wx.lavender, style = MaterialTheme.typography.labelMedium)
                WxIcon("arrow", size = 15.dp, tint = Wx.lavender)
            }
        }
    }
}

@Composable
fun Img(url: String?, modifier: Modifier = Modifier, contentScale: ContentScale = ContentScale.Crop, fallbackIcon: String = "film") =
    Img(listOfNotNull(url), modifier, contentScale, fallbackIcon)

/**
 * Image with fallbacks: each candidate is retried once after a short pause (on-demand artwork servers often fail the
 * first request), then the next candidate is tried.
 */
@Composable
fun Img(urls: List<String>, modifier: Modifier = Modifier, contentScale: ContentScale = ContentScale.Crop, fallbackIcon: String = "film") {
    val list = remember(urls) { urls.filter { it.isNotBlank() }.distinct() }
    var index by remember(list) { mutableIntStateOf(0) }
    var attempt by remember(list) { mutableIntStateOf(0) }
    var failed by remember(list) { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    Box(modifier.background(Brush.linearGradient(listOf(Color(0xFF1F1A2B), Color(0xFF15121C)))), contentAlignment = Alignment.Center) {
        WxIcon(fallbackIcon, size = 26.dp, tint = Color(0x33FFFFFF))
        val url = list.getOrNull(index)
        if (url != null && !failed) {
            key(url, attempt) {
                AsyncImage(
                    model = ImageRequest.Builder(LocalContext.current).data(url).crossfade(260).build(),
                    contentDescription = null,
                    contentScale = contentScale,
                    modifier = Modifier.fillMaxSize(),
                    onError = {
                        scope.launch {
                            if (attempt == 0) { delay(1400); attempt = 1 }
                            else if (index < list.lastIndex) { attempt = 0; index++ }
                            else failed = true
                        }
                    },
                )
            }
        }
    }
}

@Composable
fun Modifier.sharedPoster(key: String?): Modifier {
    val shared = LocalShared.current ?: return this
    val scope = LocalRouteScope.current ?: return this
    if (key == null) return this
    return with(shared) {
        this@sharedPoster.sharedElement(rememberSharedContentState(key), animatedVisibilityScope = scope)
    }
}

@Composable
fun PosterCard(
    meta: Meta,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    width: Dp = 128.dp,
    favorite: Boolean = false,
    onFavorite: (() -> Unit)? = null,
    sharedKey: String? = null,
    progress: Float? = null,
) {
    Column(modifier.width(width)) {
        Box(
            Modifier
                .fillMaxWidth()
                .aspectRatio(2f / 3f)
                .pressable(onClick, scaleDown = 0.94f)
        ) {
            Img(
                meta.posterUrls,
                Modifier.matchParentSize().sharedPoster(sharedKey).clip(RoundedCornerShape(18.dp)).border(1.dp, Wx.lineSoft, RoundedCornerShape(18.dp)),
            )
            if (meta.imdbRating.isNotEmpty()) {
                Row(
                    Modifier.align(Alignment.TopStart).padding(8.dp).clip(RoundedCornerShape(8.dp)).background(Color(0xB30D0C10)).padding(horizontal = 6.dp, vertical = 3.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    WxIcon("star", size = 10.dp, tint = Wx.gold)
                    Spacer(Modifier.width(3.dp))
                    Text(meta.imdbRating, fontSize = 10.5.sp, fontWeight = FontWeight.W800, color = Wx.text)
                }
            }
            if (meta.directUrl.isNotEmpty()) {
                Box(Modifier.align(Alignment.BottomStart).padding(10.dp).size(8.dp).clip(CircleShape).background(Wx.mint))
            }
            if (onFavorite != null) {
                val tint by animateColorAsState(if (favorite) Wx.pink else Color.White, label = "fav")
                Box(
                    Modifier.align(Alignment.TopEnd).padding(7.dp).size(32.dp).clip(CircleShape).background(Color(0x990D0C10)).pressable(onFavorite, scaleDown = 0.8f),
                    contentAlignment = Alignment.Center,
                ) { WxIcon("heart", size = 15.dp, tint = tint) }
            }
            if (progress != null && progress > 0f) {
                Box(Modifier.align(Alignment.BottomCenter).padding(10.dp).fillMaxWidth().height(4.dp).clip(RoundedCornerShape(2.dp)).background(Color(0x55FFFFFF))) {
                    Box(Modifier.fillMaxWidth(progress).height(4.dp).background(Wx.lavender))
                }
            }
        }
        Spacer(Modifier.height(9.dp))
        Text(meta.name, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(
            listOfNotNull(meta.releaseInfo.take(9).ifEmpty { null }, meta.typeLabel).joinToString("  ·  "),
            style = MaterialTheme.typography.bodySmall, maxLines = 1,
        )
    }
}

@Composable
fun PosterSkeleton(width: Dp = 128.dp) {
    Column(Modifier.width(width)) {
        Box(Modifier.fillMaxWidth().aspectRatio(2f / 3f).shimmer(RoundedCornerShape(18.dp)))
        Spacer(Modifier.height(10.dp))
        Box(Modifier.width(width * 0.8f).height(12.dp).shimmer(RoundedCornerShape(6.dp)))
        Spacer(Modifier.height(6.dp))
        Box(Modifier.width(width * 0.5f).height(10.dp).shimmer(RoundedCornerShape(6.dp)))
    }
}

@Composable
fun EmptyState(icon: String, title: String, text: String, modifier: Modifier = Modifier, action: (@Composable () -> Unit)? = null) {
    Column(
        modifier.fillMaxWidth().padding(horizontal = 28.dp, vertical = 26.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            Modifier.size(62.dp).clip(RoundedCornerShape(22.dp)).background(Wx.plum).border(1.dp, Wx.plumLine, RoundedCornerShape(22.dp)),
            contentAlignment = Alignment.Center,
        ) { WxIcon(icon, size = 27.dp, tint = Wx.lavender) }
        Spacer(Modifier.height(16.dp))
        Text(title, style = MaterialTheme.typography.titleLarge, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        Spacer(Modifier.height(6.dp))
        Text(text, style = MaterialTheme.typography.bodyMedium, color = Wx.muted, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        if (action != null) { Spacer(Modifier.height(18.dp)); action() }
    }
}

@Composable
fun WxField(
    value: String,
    onChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    icon: String? = null,
    singleLine: Boolean = true,
    keyboard: KeyboardType = KeyboardType.Text,
    imeAction: ImeAction = ImeAction.Done,
    onDone: () -> Unit = {},
    minLines: Int = 1,
    password: Boolean = false,
    trailing: (@Composable () -> Unit)? = null,
) {
    OutlinedTextField(
        value = value,
        onValueChange = onChange,
        modifier = modifier.fillMaxWidth(),
        placeholder = { Text(placeholder, color = Color(0xFF777E98), style = MaterialTheme.typography.bodyLarge, maxLines = 1) },
        leadingIcon = icon?.let { { WxIcon(it, size = 19.dp, tint = Wx.muted) } },
        trailingIcon = trailing,
        singleLine = singleLine,
        minLines = minLines,
        textStyle = MaterialTheme.typography.bodyLarge,
        shape = RoundedCornerShape(16.dp),
        visualTransformation = if (password) androidx.compose.ui.text.input.PasswordVisualTransformation() else androidx.compose.ui.text.input.VisualTransformation.None,
        keyboardOptions = KeyboardOptions(keyboardType = keyboard, imeAction = imeAction),
        keyboardActions = KeyboardActions(onDone = { onDone() }, onSearch = { onDone() }, onGo = { onDone() }, onSend = { onDone() }),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = Wx.lavender,
            unfocusedBorderColor = Wx.line,
            focusedContainerColor = Color(0xFF110F17),
            unfocusedContainerColor = Color(0xFF110F17),
            cursorColor = Wx.lavender,
            focusedTextColor = Wx.text,
            unfocusedTextColor = Wx.text,
        ),
    )
}

@Composable
fun Card(modifier: Modifier = Modifier, padding: Dp = 18.dp, bg: Color = Wx.panel, border: Color = Wx.line, shape: Shape = RoundedCornerShape(24.dp), content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier.clip(shape).background(bg).border(1.dp, border, shape).padding(padding),
        content = content,
    )
}

@Composable
fun WxSheet(title: String, onDismiss: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = state,
        containerColor = Color(0xFF17131F),
        contentColor = Wx.text,
        scrimColor = Color(0xB3000000),
        shape = RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp),
        dragHandle = {
            Box(Modifier.padding(top = 12.dp, bottom = 6.dp).width(42.dp).height(5.dp).clip(CircleShape).background(Color(0x33FFFFFF)))
        },
    ) {
        Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 22.dp).padding(bottom = 18.dp)) {
            Text(title, style = MaterialTheme.typography.headlineMedium, modifier = Modifier.padding(vertical = 10.dp))
            content()
        }
    }
}

@Composable
fun LiveDot(color: Color = Wx.mint, size: Dp = 8.dp) {
    val t = rememberInfiniteTransition(label = "live")
    val a by t.animateFloat(0.35f, 1f, infiniteRepeatable(tween(900), androidx.compose.animation.core.RepeatMode.Reverse), label = "a")
    Box(Modifier.size(size).graphicsLayer { alpha = a }.clip(CircleShape).background(color))
}

@Composable
fun BoxScope.TopScrim(height: Dp = 140.dp) {
    Box(Modifier.align(Alignment.TopCenter).fillMaxWidth().height(height).background(Brush.verticalGradient(listOf(Color(0xCC0D0C10), Color.Transparent))))
}

@Composable
fun Divider(modifier: Modifier = Modifier) = Box(modifier.fillMaxWidth().height(1.dp).background(Wx.line))

fun BorderStroke.none() = this

private val localImages = android.util.LruCache<String, androidx.compose.ui.graphics.ImageBitmap>(16)

/** Small local pictures (profile photos): decoded once off the main thread and kept in memory. */
@Composable
private fun rememberLocalImage(path: String?): androidx.compose.ui.graphics.ImageBitmap? {
    if (path.isNullOrBlank()) return null
    val img by androidx.compose.runtime.produceState<androidx.compose.ui.graphics.ImageBitmap?>(localImages.get(path), path) {
        if (value != null) return@produceState
        val decoded: androidx.compose.ui.graphics.ImageBitmap? = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            runCatching { android.graphics.BitmapFactory.decodeFile(path)?.asImageBitmap() }.getOrNull()
        }
        if (decoded != null) { localImages.put(path, decoded); value = decoded }
    }
    return img
}
