package com.watchx.app.cast

import android.content.Context
import android.net.wifi.WifiManager
import com.watchx.app.core.await
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.SocketTimeoutException
import java.util.concurrent.TimeUnit

/** A UPnP/DLNA MediaRenderer (Smart TVs from Samsung, LG, Sony, TCL, Philips, Roku, Kodi…). */
data class DlnaDevice(val location: String, val name: String, val model: String, val avTransport: String)

object Dlna {
    private const val ST_RENDERER = "urn:schemas-upnp-org:device:MediaRenderer:1"
    private const val ST_AVT = "urn:schemas-upnp-org:service:AVTransport:1"

    /** SSDP discovery: calls [found] for each renderer on the Wi-Fi network, for [millis]. */
    suspend fun discover(context: Context, http: OkHttpClient, millis: Long, found: (DlnaDevice) -> Unit) = withContext(Dispatchers.IO) {
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val lock = wifi?.createMulticastLock("watchx-dlna")?.apply { setReferenceCounted(false); runCatching { acquire() } }
        val seen = HashSet<String>()
        try {
            DatagramSocket(null).use { sock ->
                sock.reuseAddress = true
                sock.bind(InetSocketAddress(0))
                sock.soTimeout = 700
                val group = InetAddress.getByName("239.255.255.250")
                fun search(st: String) {
                    val msg = "M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 2\r\nST: $st\r\nUSER-AGENT: Android UPnP/1.1 WatchX/1.1\r\n\r\n"
                    val b = msg.toByteArray()
                    runCatching { sock.send(DatagramPacket(b, b.size, group, 1900)) }
                }
                val end = System.currentTimeMillis() + millis
                var nextSearch = 0L
                val buf = ByteArray(4096)
                while (isActive && System.currentTimeMillis() < end) {
                    if (System.currentTimeMillis() >= nextSearch) {
                        search(ST_RENDERER); search(ST_AVT)
                        nextSearch = System.currentTimeMillis() + 2500
                    }
                    val pkt = DatagramPacket(buf, buf.size)
                    try { sock.receive(pkt) } catch (_: SocketTimeoutException) { continue } catch (_: Exception) { continue }
                    val text = String(pkt.data, 0, pkt.length)
                    val loc = Regex("(?im)^location:\\s*(\\S+)").find(text)?.groupValues?.get(1) ?: continue
                    if (!seen.add(loc)) continue
                    launch {
                        withTimeoutOrNull(4000) { runCatching { describe(http, loc) }.getOrNull() }?.let(found)
                    }
                }
            }
        } finally {
            runCatching { lock?.release() }
        }
    }

    internal suspend fun describe(http: OkHttpClient, location: String): DlnaDevice? {
        val xml = http.newCall(Request.Builder().url(location).build()).await().use { it.body?.string() } ?: return null
        val name = tag(xml, "friendlyName") ?: return null
        val model = listOfNotNull(tag(xml, "manufacturer"), tag(xml, "modelName")).joinToString(" ").trim()
        val services = Regex("<service>(.*?)</service>", RegexOption.DOT_MATCHES_ALL).findAll(xml).map { it.groupValues[1] }
        val avt = services.firstOrNull { tag(it, "serviceType")?.contains("AVTransport") == true } ?: return null
        val control = tag(avt, "controlURL") ?: return null
        val base = tag(xml, "URLBase")?.takeIf { it.startsWith("http") } ?: location
        val url = java.net.URI(base).resolve(control.trim()).toString()
        return DlnaDevice(location, unescape(name), unescape(model), url)
    }

    internal fun tag(xml: String, name: String): String? =
        Regex("<(?:\\w+:)?$name(?:\\s[^>]*)?>(.*?)</(?:\\w+:)?$name>", RegexOption.DOT_MATCHES_ALL).find(xml)?.groupValues?.get(1)?.trim()

    internal fun esc(s: String) = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&apos;")
    internal fun unescape(s: String) = s.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&apos;", "'").replace("&amp;", "&")

    internal fun hms(ms: Long): String {
        val t = (ms / 1000).coerceAtLeast(0)
        return "%02d:%02d:%02d".format(t / 3600, (t / 60) % 60, t % 60)
    }

    internal fun parseHms(s: String?): Long {
        val p = s?.trim()?.split(":") ?: return 0
        if (p.size != 3) return 0
        return runCatching { ((p[0].toLong() * 3600) + (p[1].toLong() * 60) + p[2].toDouble()).times(1000).toLong() }.getOrDefault(0)
    }

    fun didl(m: RemoteMedia): String {
        val dlnaMime = if (m.mime.contains("mpegurl", true)) "application/vnd.apple.mpegurl" else m.mime
        val sub = m.subs.firstOrNull()
        return buildString {
            append("<DIDL-Lite xmlns=\"urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/\" xmlns:dc=\"http://purl.org/dc/elements/1.1/\" ")
            append("xmlns:upnp=\"urn:schemas-upnp-org:metadata-1-0/upnp/\" xmlns:dlna=\"urn:schemas-dlna-org:metadata-1-0/\" xmlns:sec=\"http://www.sec.co.kr/\">")
            append("<item id=\"0\" parentID=\"-1\" restricted=\"1\">")
            append("<dc:title>").append(esc(m.title)).append("</dc:title>")
            append("<upnp:class>object.item.videoItem.movie</upnp:class>")
            m.poster?.takeIf { it.startsWith("http") }?.let { append("<upnp:albumArtURI>").append(esc(it)).append("</upnp:albumArtURI>") }
            if (sub != null) {
                append("<sec:CaptionInfoEx sec:type=\"srt\">").append(esc(sub.srtUrl)).append("</sec:CaptionInfoEx>")
                append("<sec:CaptionInfo sec:type=\"srt\">").append(esc(sub.srtUrl)).append("</sec:CaptionInfo>")
            }
            append("<res protocolInfo=\"http-get:*:").append(dlnaMime)
            append(":DLNA.ORG_OP=01;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000\">")
            append(esc(m.url)).append("</res>")
            if (sub != null) append("<res protocolInfo=\"http-get:*:text/srt:*\">").append(esc(sub.srtUrl)).append("</res>")
            append("</item></DIDL-Lite>")
        }
    }
}

/** Controls a DLNA renderer through AVTransport SOAP calls, polling its state every second. */
class DlnaTarget(
    val device: DlnaDevice,
    httpBase: OkHttpClient,
    private val scope: CoroutineScope,
    private val onChange: () -> Unit,
) : SnapshotTarget() {
    override val name = device.name
    override val kind = CastKind.Dlna
    private val http = httpBase.newBuilder().callTimeout(8, TimeUnit.SECONDS).build()
    private var poll: Job? = null
    @Volatile private var lastState = ""
    @Volatile private var loaded = false
    @Volatile private var quietUntil = 0L

    private suspend fun soap(action: String, args: String): String = withContext(Dispatchers.IO) {
        val env = "<?xml version=\"1.0\" encoding=\"utf-8\"?>" +
            "<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">" +
            "<s:Body><u:$action xmlns:u=\"urn:schemas-upnp-org:service:AVTransport:1\"><InstanceID>0</InstanceID>$args</u:$action></s:Body></s:Envelope>"
        val req = Request.Builder().url(device.avTransport)
            .post(env.toByteArray().toRequestBody("text/xml; charset=\"utf-8\"".toMediaType()))
            .header("SOAPAction", "\"urn:schemas-upnp-org:service:AVTransport:1#$action\"")
            .build()
        http.newCall(req).await().use { r ->
            val body = r.body?.string() ?: ""
            if (!r.isSuccessful) throw IllegalStateException(Dlna.tag(body, "errorDescription") ?: "A TV recusou o comando ($action).")
            body
        }
    }

    override suspend fun load(media: RemoteMedia, startMs: Long, play: Boolean) {
        loaded = false
        runCatching { soap("Stop", "") }
        try {
            soap("SetAVTransportURI", "<CurrentURI>${Dlna.esc(media.url)}</CurrentURI><CurrentURIMetaData>${Dlna.esc(Dlna.didl(media))}</CurrentURIMetaData>")
        } catch (e: Exception) {
            throw IllegalStateException("A TV não aceitou este vídeo. ${e.message ?: ""}".trim())
        }
        soap("Play", "<Speed>1</Speed>")
        snap(startMs, true)
        snapBuffering = true
        loaded = true
        startPolling()
        // Many TVs only accept Seek once playback has started.
        scope.launch {
            val ok = withTimeoutOrNull(20_000) {
                while (lastState != "PLAYING" && lastState != "PAUSED_PLAYBACK") delay(400)
                true
            } ?: false
            if (!ok) return@launch
            if (startMs > 3000) runCatching { soap("Seek", "<Unit>REL_TIME</Unit><Target>${Dlna.hms(startMs)}</Target>") }
            if (!play) runCatching { soap("Pause", "") }
        }
    }

    /** Transport state and current URI, to see if the TV still plays what WatchX sent. */
    suspend fun probe(): Pair<String, String> {
        val t = soap("GetTransportInfo", "")
        val m = soap("GetMediaInfo", "")
        return (Dlna.tag(t, "CurrentTransportState") ?: "") to Dlna.unescape(Dlna.tag(m, "CurrentURI") ?: "")
    }

    /** Takes over a video the TV is already playing (after the app was closed). */
    fun resumeWatching(state: String) {
        lastState = state
        loaded = true
        startPolling()
    }

    var tag: String? = null
    override fun nowPlayingTag(): String? = tag

    private fun startPolling() {
        poll?.cancel()
        poll = scope.launch(Dispatchers.IO) {
            while (isActive) {
                runCatching {
                    val t = soap("GetTransportInfo", "")
                    val state = Dlna.tag(t, "CurrentTransportState") ?: ""
                    val p = soap("GetPositionInfo", "")
                    val pos = Dlna.parseHms(Dlna.tag(p, "RelTime"))
                    val dur = Dlna.parseHms(Dlna.tag(p, "TrackDuration"))
                    if (System.currentTimeMillis() > quietUntil) {
                        val ended = state == "STOPPED" && lastState == "PLAYING" && dur > 0 && dur - snapPos < 8000
                        lastState = state
                        snapBuffering = state == "TRANSITIONING"
                        if (dur > 0) snapDuration = dur
                        snapEnded = ended || (snapEnded && state == "STOPPED")
                        snap(pos, state == "PLAYING" || state == "TRANSITIONING")
                        withContext(Dispatchers.Main) { onChange() }
                    }
                }
                delay(1000)
            }
        }
    }

    private fun command(optimistic: () -> Unit, action: String, args: String = "") {
        optimistic()
        quietUntil = System.currentTimeMillis() + 1500
        onChange()
        scope.launch { runCatching { soap(action, args) } }
    }

    override fun play() = command({ snap(extrapolated(), true) }, "Play", "<Speed>1</Speed>")
    override fun pause() = command({ snap(extrapolated(), false) }, "Pause")
    override fun seek(ms: Long) = command({ snap(ms, snapPlaying) }, "Seek", "<Unit>REL_TIME</Unit><Target>${Dlna.hms(ms)}</Target>")
    override fun position(): Long = extrapolated()

    override fun stop() {
        poll?.cancel()
        if (loaded) scope.launch { runCatching { soap("Stop", "") } }
        loaded = false
    }
}
