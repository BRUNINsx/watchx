package com.luminote.game

import android.content.res.AssetManager
import android.webkit.WebResourceResponse
import androidx.webkit.WebViewAssetLoader
import java.io.ByteArrayInputStream
import java.io.IOException
import java.util.Locale

/**
 * Serves `assets/game/…` for WebViewAssetLoader with explicit MIME types.
 * ES module scripts are rejected by Chromium without a JavaScript MIME type, and
 * the platform guesser does not know every extension we ship (woff2, ogg, lnchart…).
 */
class GameAssetsHandler(private val assets: AssetManager, private val root: String = "game") :
    WebViewAssetLoader.PathHandler {

    override fun handle(path: String): WebResourceResponse {
        val clean = path.substringBefore('?').substringBefore('#').trimStart('/').ifEmpty { "index.html" }
        if (clean.split('/').any { it == ".." }) return notFound()
        val assetPath = "$root/$clean"
        return try {
            val stream = assets.open(assetPath, AssetManager.ACCESS_STREAMING)
            val mime = mimeFor(clean)
            val encoding = if (mime.startsWith("text/") || mime == "application/json") "utf-8" else null
            WebResourceResponse(mime, encoding, stream).apply {
                responseHeaders = mapOf(
                    "Cache-Control" to "no-cache",
                    "Access-Control-Allow-Origin" to "*",
                    "X-Content-Type-Options" to "nosniff",
                )
            }
        } catch (_: IOException) {
            notFound()
        }
    }

    private fun notFound(): WebResourceResponse =
        WebResourceResponse("text/plain", "utf-8", 404, "Not Found", mapOf("Cache-Control" to "no-cache"), ByteArrayInputStream(ByteArray(0)))

    companion object {
        private val MIME = mapOf(
            "html" to "text/html",
            "htm" to "text/html",
            "js" to "text/javascript",
            "mjs" to "text/javascript",
            "css" to "text/css",
            "json" to "application/json",
            "lnchart" to "application/json",
            "map" to "application/json",
            "txt" to "text/plain",
            "md" to "text/plain",
            "svg" to "image/svg+xml",
            "png" to "image/png",
            "jpg" to "image/jpeg",
            "jpeg" to "image/jpeg",
            "webp" to "image/webp",
            "avif" to "image/avif",
            "gif" to "image/gif",
            "ico" to "image/x-icon",
            "ogg" to "audio/ogg",
            "oga" to "audio/ogg",
            "opus" to "audio/ogg",
            "mp3" to "audio/mpeg",
            "m4a" to "audio/mp4",
            "wav" to "audio/wav",
            "flac" to "audio/flac",
            "mp4" to "video/mp4",
            "webm" to "video/webm",
            "woff2" to "font/woff2",
            "woff" to "font/woff",
            "ttf" to "font/ttf",
            "otf" to "font/otf",
            "wasm" to "application/wasm",
        )

        fun mimeFor(path: String): String {
            val ext = path.substringAfterLast('.', "").lowercase(Locale.ROOT)
            return MIME[ext] ?: "application/octet-stream"
        }
    }
}
