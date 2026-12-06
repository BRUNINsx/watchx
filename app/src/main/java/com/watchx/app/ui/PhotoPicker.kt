package com.watchx.app.ui

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import kotlin.math.min

private const val AVATAR_PX = 384

/** Center-crops the picked image to a small square JPEG in app storage and returns its path. */
suspend fun saveAvatar(context: Context, uri: Uri, profileId: String): String = withContext(Dispatchers.IO) {
    val src: Bitmap = if (Build.VERSION.SDK_INT >= 28) {
        ImageDecoder.decodeBitmap(ImageDecoder.createSource(context.contentResolver, uri)) { d, info, _ ->
            val s = min(info.size.width, info.size.height)
            if (s > AVATAR_PX * 2) {
                val f = (AVATAR_PX * 2f) / s
                d.setTargetSize((info.size.width * f).toInt().coerceAtLeast(1), (info.size.height * f).toInt().coerceAtLeast(1))
            }
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
    } else {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (min(bounds.outWidth, bounds.outHeight) / (sample * 2) >= AVATAR_PX) sample *= 2
        context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = sample }) }
            ?: throw IllegalStateException("Não foi possível abrir a imagem.")
    }
    val side = min(src.width, src.height)
    val square = Bitmap.createBitmap(src, (src.width - side) / 2, (src.height - side) / 2, side, side)
    val out = if (side > AVATAR_PX) Bitmap.createScaledBitmap(square, AVATAR_PX, AVATAR_PX, true) else square
    val dir = File(context.filesDir, "avatars").apply { mkdirs() }
    val file = File(dir, "$profileId-${System.currentTimeMillis()}.jpg")
    file.outputStream().use { out.compress(Bitmap.CompressFormat.JPEG, 88, it) }
    if (out !== square) out.recycle()
    if (square !== src) square.recycle()
    src.recycle()
    file.absolutePath
}

/** Returns a launcher that opens the system photo picker and sets the result as [profileId]'s picture. */
@Composable
fun rememberPhotoPicker(app: AppState, profileId: () -> String?): () -> Unit {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        val id = profileId() ?: return@rememberLauncherForActivityResult
        if (uri != null) scope.launch {
            runCatching { saveAvatar(ctx, uri, id) }
                .onSuccess { app.store.setPhoto(id, it); app.toast("Foto de perfil atualizada.", ToastKind.Success) }
                .onFailure { app.toast("Não foi possível usar essa imagem.", ToastKind.Error) }
        }
    }
    return {
        runCatching { launcher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
            .onFailure { app.toast("Nenhuma galeria disponível.", ToastKind.Error) }
    }
}

/** Avatar with a small camera badge; tapping it picks a new picture. */
@Composable
fun EditableAvatar(name: String, color: androidx.compose.ui.graphics.Color, photo: String?, size: androidx.compose.ui.unit.Dp, onClick: () -> Unit) {
    androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.pressable(onClick, scaleDown = 0.92f)) {
        Avatar(name, color, size, photo = photo)
        androidx.compose.foundation.layout.Box(
            androidx.compose.ui.Modifier
                .align(androidx.compose.ui.Alignment.BottomEnd)
                .offset(x = 4.dp, y = 4.dp)
                .size(size * 0.4f)
                .clip(androidx.compose.foundation.shape.CircleShape)
                .background(com.watchx.app.ui.theme.Wx.lavender)
                .border(2.dp, com.watchx.app.ui.theme.Wx.surface, androidx.compose.foundation.shape.CircleShape),
            contentAlignment = androidx.compose.ui.Alignment.Center,
        ) { WxIcon("camera", size = size * 0.2f, tint = com.watchx.app.ui.theme.Wx.onPrimary) }
    }
}
