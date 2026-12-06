package com.watchx.app.cast

import android.content.Context
import android.net.Uri
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSpec
import com.watchx.app.torrent.TorrentEngine
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.nio.charset.Charset
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * Tiny LAN HTTP server so TVs can reach what only the phone can: torrent files being
 * downloaded, links that need special headers and subtitles converted to WebVTT.
 */
@UnstableApi
class StreamServer(private val context: Context, private val http: OkHttpClient, private val torrent: () -> TorrentEngine) {
    sealed class Entry {
        data class Web(val url: String, val headers: Map<String, String>, val mime: String?) : Entry()
        data class Torrent(val uri: Uri, val mime: String?) : Entry()
        data class Local(val uri: Uri, val mime: String?) : Entry()
        data class Sub(val url: String, val vtt: Boolean) : Entry()
    }

    private var server: ServerSocket? = null
    private val pool = Executors.newCachedThreadPool { r -> Thread(r, "wx-stream").apply { isDaemon = true } }
    private val entries = ConcurrentHashMap<String, Entry>()
    private val names = ConcurrentHashMap<String, String>()

    @Synchronized
    fun port(): Int {
        server?.takeIf { !it.isClosed }?.let { return it.localPort }
        val s = ServerSocket(0, 64, InetAddress.getByName("0.0.0.0"))
        server = s
        pool.execute {
            while (!s.isClosed) {
                val sock = runCatching { s.accept() }.getOrNull() ?: continue
                pool.execute { runCatching { handle(sock) }; runCatching { sock.close() } }
            }
        }
        return s.localPort
    }

    /** Publishes an entry and returns its URL on the local network. */
    fun publish(e: Entry, name: String): String {
        val token = UUID.randomUUID().toString().replace("-", "").take(20)
        entries[token] = e
        val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_").takeLast(60).ifEmpty { "video" }
        names[token] = safe
        return "http://${lanIp() ?: "127.0.0.1"}:${port()}/m/$token/$safe"
    }

    /** True when [url] is served by this phone (so the app must stay alive while it plays). */
    fun owns(url: String): Boolean = server?.let { url.contains(":${it.localPort}/m/") } == true

    fun clear() { entries.clear(); names.clear() }

    // ---- HTTP -----------------------------------------------------------------------------

    private fun readLine(i: InputStream): String? {
        val sb = StringBuilder()
        while (true) {
            val c = i.read()
            if (c == -1) return if (sb.isEmpty()) null else sb.toString()
            if (c == '\n'.code) return sb.toString().trimEnd('\r')
            sb.append(c.toChar())
            if (sb.length > 8192) return null
        }
    }

    private fun handle(sock: Socket) {
        sock.soTimeout = 60_000
        val input = BufferedInputStream(sock.getInputStream())
        val first = readLine(input) ?: return
        val parts = first.split(" ")
        if (parts.size < 2) return
        val method = parts[0].uppercase()
        val path = parts[1]
        val headers = HashMap<String, String>()
        while (true) {
            val l = readLine(input) ?: break
            if (l.isEmpty()) break
            val i = l.indexOf(':')
            if (i > 0) headers[l.substring(0, i).trim().lowercase()] = l.substring(i + 1).trim()
        }
        val out = BufferedOutputStream(sock.getOutputStream(), 64 * 1024)
        if (method == "OPTIONS") { respond(out, 204, "No Content", baseHeaders(), null); return }
        val rel = path.removePrefix("/m/")
        val token = rel.substringBefore('/').substringBefore('?')
        val rest = rel.substringAfter('/', "")
        val e = entries[token]
        if (e == null) { respond(out, 404, "Not Found", baseHeaders(), "not found".toByteArray()); return }
        val range = headers["range"]
        val head = method == "HEAD"
        when (e) {
            is Entry.Torrent -> serveTorrent(out, e, range, head)
            is Entry.Local -> serveLocal(out, e, range, head)
            is Entry.Web -> {
                // Relative HLS/DASH segments come back as /m/<token>/<segment>: resolve them against the original URL.
                val sub = rest.isNotEmpty() && rest != names[token]
                val url = if (sub) e.url.toHttpUrlOrNull()?.resolve(rest)?.toString() ?: e.url else e.url
                serveWeb(out, e, url, sub, range, head)
            }
            is Entry.Sub -> serveSub(out, e, head)
        }
    }

    private fun baseHeaders(): MutableMap<String, String> = linkedMapOf(
        "Access-Control-Allow-Origin" to "*",
        "Access-Control-Allow-Methods" to "GET, HEAD, OPTIONS",
        "Access-Control-Allow-Headers" to "Range, Content-Type, Accept-Encoding",
        "Access-Control-Expose-Headers" to "Content-Length, Content-Range, Accept-Ranges",
        "Connection" to "close",
    )

    private fun mediaHeaders(mime: String): MutableMap<String, String> = baseHeaders().apply {
        put("Content-Type", mime)
        put("Accept-Ranges", "bytes")
        put("transferMode.dlna.org", "Streaming")
        put("contentFeatures.dlna.org", "DLNA.ORG_OP=01;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000")
    }

    private fun respond(out: OutputStream, code: Int, msg: String, headers: Map<String, String>, body: ByteArray?) {
        val sb = StringBuilder("HTTP/1.1 $code $msg\r\n")
        headers.forEach { (k, v) -> sb.append(k).append(": ").append(v).append("\r\n") }
        if (body != null && !headers.containsKey("Content-Length")) sb.append("Content-Length: ${body.size}\r\n")
        sb.append("\r\n")
        out.write(sb.toString().toByteArray())
        body?.let { out.write(it) }
        out.flush()
    }

    private fun parseRange(range: String?, size: Long): Pair<Long, Long>? {
        val m = Regex("bytes=(\\d*)-(\\d*)").find(range ?: return null) ?: return null
        val a = m.groupValues[1]
        val b = m.groupValues[2]
        return when {
            a.isEmpty() && b.isNotEmpty() -> (size - b.toLong()).coerceAtLeast(0) to size - 1
            a.isNotEmpty() -> a.toLong() to (b.toLongOrNull() ?: (size - 1)).coerceAtMost(size - 1)
            else -> null
        }
    }

    private fun serveTorrent(out: OutputStream, e: Entry.Torrent, range: String?, head: Boolean) {
        val engine = torrent()
        val tf = engine.find(e.uri)
        if (tf == null) { respond(out, 410, "Gone", baseHeaders(), null); return }
        val size = tf.size
        val r = parseRange(range, size)
        val start = r?.first ?: 0L
        val end = r?.second ?: (size - 1)
        if (start >= size) { respond(out, 416, "Range Not Satisfiable", baseHeaders().apply { put("Content-Range", "bytes */$size") }, null); return }
        val len = end - start + 1
        val h = mediaHeaders(e.mime ?: "video/mp4").apply {
            put("Content-Length", len.toString())
            if (r != null) put("Content-Range", "bytes $start-$end/$size")
        }
        respond(out, if (r != null) 206 else 200, if (r != null) "Partial Content" else "OK", h, null)
        if (head) return
        val ds = engine.dataSourceFactory().createDataSource()
        try {
            ds.open(DataSpec.Builder().setUri(e.uri).setPosition(start).setLength(len).build())
            val buf = ByteArray(64 * 1024)
            var left = len
            while (left > 0) {
                val n = ds.read(buf, 0, minOf(buf.size.toLong(), left).toInt())
                if (n == C.RESULT_END_OF_INPUT || n < 0) break
                out.write(buf, 0, n)
                left -= n
            }
            out.flush()
        } finally {
            runCatching { ds.close() }
        }
    }

    private fun serveLocal(out: OutputStream, e: Entry.Local, range: String?, head: Boolean) {
        val afd = context.contentResolver.openAssetFileDescriptor(e.uri, "r") ?: run { respond(out, 404, "Not Found", baseHeaders(), null); return }
        afd.use { fd ->
            val size = fd.length.takeIf { it > 0 } ?: fd.parcelFileDescriptor.statSize
            val r = parseRange(range, size)
            val start = r?.first ?: 0L
            val end = r?.second ?: (size - 1)
            if (start >= size) { respond(out, 416, "Range Not Satisfiable", baseHeaders().apply { put("Content-Range", "bytes */$size") }, null); return }
            val len = end - start + 1
            val h = mediaHeaders(e.mime ?: "video/mp4").apply {
                put("Content-Length", len.toString())
                if (r != null) put("Content-Range", "bytes $start-$end/$size")
            }
            respond(out, if (r != null) 206 else 200, if (r != null) "Partial Content" else "OK", h, null)
            if (head) return
            fd.createInputStream().use { src ->
                var skip = start
                while (skip > 0) { val n = src.skip(skip); if (n <= 0) break; skip -= n }
                val buf = ByteArray(64 * 1024)
                var left = len
                while (left > 0) {
                    val n = src.read(buf, 0, minOf(buf.size.toLong(), left).toInt())
                    if (n < 0) break
                    out.write(buf, 0, n)
                    left -= n
                }
                out.flush()
            }
        }
    }

    private fun serveWeb(out: OutputStream, e: Entry.Web, url: String, sub: Boolean, range: String?, head: Boolean) {
        val req = Request.Builder().url(url).apply {
            e.headers.forEach { (k, v) -> header(k, v) }
            if (range != null) header("Range", range)
            if (head) head()
        }.build()
        http.newCall(req).execute().use { res ->
            val upstream = res.header("Content-Type")
            val h = mediaHeaders(if (sub) upstream ?: "application/octet-stream" else e.mime ?: upstream?.takeIf { it.startsWith("video") || it.startsWith("audio") || it.contains("mpegurl", true) } ?: "video/mp4")
            res.header("Content-Length")?.let { h["Content-Length"] = it }
            res.header("Content-Range")?.let { h["Content-Range"] = it }
            val code = if (res.code == 206) 206 else if (res.isSuccessful) 200 else res.code
            respond(out, code, if (code == 206) "Partial Content" else if (code == 200) "OK" else "Error", h, null)
            if (head) return
            val body = res.body ?: return
            body.byteStream().use { src -> src.copyTo(out, 64 * 1024) }
            out.flush()
        }
    }

    private fun serveSub(out: OutputStream, e: Entry.Sub, head: Boolean) {
        val raw = http.newCall(Request.Builder().url(e.url).build()).execute().use { it.body?.bytes() ?: ByteArray(0) }
        var text = String(raw, Charsets.UTF_8)
        if (text.contains('�')) text = String(raw, Charset.forName("windows-1252"))
        text = text.removePrefix("﻿").replace("\r\n", "\n")
        val body = if (e.vtt) {
            if (text.trimStart().startsWith("WEBVTT")) text
            else "WEBVTT\n\n" + text.replace(Regex("(\\d{2}:\\d{2}:\\d{2}),(\\d{3})"), "$1.$2")
        } else text
        val h = baseHeaders().apply { put("Content-Type", if (e.vtt) "text/vtt; charset=utf-8" else "application/x-subrip; charset=utf-8") }
        val bytes = body.toByteArray(Charsets.UTF_8)
        h["Content-Length"] = bytes.size.toString()
        respond(out, 200, "OK", h, if (head) null else bytes)
    }

    companion object {
        fun lanIp(): String? = runCatching {
            NetworkInterface.getNetworkInterfaces().toList()
                .filter { it.isUp && !it.isLoopback && !it.isVirtual }
                .sortedBy { n ->
                    when {
                        n.name.startsWith("wlan") -> 0
                        n.name.startsWith("eth") -> 1
                        n.name.startsWith("ap") || n.name.startsWith("swlan") -> 2
                        else -> 3
                    }
                }
                .flatMap { it.inetAddresses.toList() }
                .firstOrNull { it is Inet4Address && it.isSiteLocalAddress }
                ?.hostAddress
        }.getOrNull()
    }
}
