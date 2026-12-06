package com.watchx.app.cast

import android.net.Uri
import androidx.test.core.app.ApplicationProvider
import okhttp3.mockwebserver.Dispatcher
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.RecordedRequest
import okio.Buffer
import com.watchx.app.Graph
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.runBlocking
import okhttp3.OkHttpClient
import okhttp3.Request
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.io.File
import java.util.Collections

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class CastTest {
    private val http = OkHttpClient()

    @Test
    fun streamServerServesRangesProxiesAndConvertsSubtitles() {
        val ctx = ApplicationProvider.getApplicationContext<android.content.Context>()
        val bytes = ByteArray(200_000) { (it % 251).toByte() }
        val file = File(ctx.cacheDir, "v.mp4").apply { writeBytes(bytes) }

        // Upstream that needs a header (like some addon links).
        val up = MockWebServer()
        up.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse = when (request.path) {
                "/video.mp4" -> {
                    if (request.getHeader("Referer") != "https://site") MockResponse().setResponseCode(403)
                    else {
                        val m = Regex("bytes=(\\d+)-(\\d+)").find(request.getHeader("Range") ?: "")
                        val (a, b) = if (m != null) m.groupValues[1].toInt() to m.groupValues[2].toInt() else 0 to bytes.size - 1
                        MockResponse().setResponseCode(if (m != null) 206 else 200).addHeader("Content-Type", "video/mp4")
                            .apply { if (m != null) addHeader("Content-Range", "bytes $a-$b/${bytes.size}") }
                            .setBody(Buffer().write(bytes, a, b - a + 1))
                    }
                }
                "/sub.srt" -> MockResponse().setBody("1\r\n00:00:01,500 --> 00:00:03,000\r\nOlá, mundo!\r\n")
                else -> MockResponse().setResponseCode(404)
            }
        }
        up.start()
        try {
            val server = StreamServer(ctx, http) { Graph.torrent }
            // Local file with a range request.
            shadowOf(ctx.contentResolver)
            val local = server.publish(StreamServer.Entry.Local(Uri.fromFile(file), "video/mp4"), "v.mp4")
            http.newCall(Request.Builder().url(local).header("Range", "bytes=100-1099").build()).execute().use { r ->
                assertEquals(206, r.code)
                assertEquals("bytes 100-1099/200000", r.header("Content-Range"))
                assertEquals("*", r.header("Access-Control-Allow-Origin"))
                val body = r.body!!.bytes()
                assertEquals(1000, body.size)
                assertEquals(bytes[100], body[0])
            }
            // Proxy that adds the header the upstream wants.
            val proxied = server.publish(StreamServer.Entry.Web(up.url("/video.mp4").toString(), mapOf("Referer" to "https://site"), null), "video.mp4")
            http.newCall(Request.Builder().url(proxied).header("Range", "bytes=0-9").build()).execute().use { r ->
                assertEquals(206, r.code)
                assertEquals(10, r.body!!.bytes().size)
                assertTrue(r.header("contentFeatures.dlna.org")!!.startsWith("DLNA.ORG_OP=01"))
            }
            // SRT → WebVTT for Chromecast.
            val vtt = server.publish(StreamServer.Entry.Sub(up.url("/sub.srt").toString(), vtt = true), "sub.vtt")
            http.newCall(Request.Builder().url(vtt).build()).execute().use { r ->
                val text = r.body!!.string()
                assertTrue(text, text.startsWith("WEBVTT"))
                assertTrue(text, text.contains("00:00:01.500 --> 00:00:03.000"))
                assertTrue(text.contains("Olá, mundo!"))
            }
        } finally {
            up.shutdown()
        }
    }

    @Test
    fun dlnaRendererGetsTheVideoAndFollowsControls() = runBlocking {
        val actions = Collections.synchronizedList(mutableListOf<Pair<String, String>>())
        val tv = MockWebServer()
        tv.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse {
                if (request.path == "/desc.xml") return MockResponse().setBody(
                    """<?xml version="1.0"?><root xmlns="urn:schemas-upnp-org:device-1-0"><device>
                    <deviceType>urn:schemas-upnp-org:device:MediaRenderer:1</deviceType><friendlyName>[TV] Samsung &amp; Co</friendlyName>
                    <manufacturer>Samsung Electronics</manufacturer><modelName>UN55</modelName><serviceList>
                    <service><serviceType>urn:schemas-upnp-org:service:RenderingControl:1</serviceType><controlURL>/rc</controlURL></service>
                    <service><serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType><controlURL>/upnp/control/AVTransport1</controlURL></service>
                    </serviceList></device></root>"""
                )
                val action = request.getHeader("SOAPAction")!!.substringAfter('#').trim('"')
                actions += action to request.body.readUtf8()
                val inner = when (action) {
                    "GetTransportInfo" -> "<CurrentTransportState>PLAYING</CurrentTransportState><CurrentTransportStatus>OK</CurrentTransportStatus>"
                    "GetPositionInfo" -> "<Track>1</Track><TrackDuration>0:42:00</TrackDuration><RelTime>0:01:05</RelTime>"
                    else -> ""
                }
                return MockResponse().setBody(
                    """<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:${action}Response xmlns:u="urn:schemas-upnp-org:service:AVTransport:1">$inner</u:${action}Response></s:Body></s:Envelope>"""
                )
            }
        }
        tv.start()
        val port = tv.port
        try {
            val dev = Dlna.describe(http, tv.url("/desc.xml").toString())!!
            assertEquals("[TV] Samsung & Co", dev.name)
            assertEquals(tv.url("/upnp/control/AVTransport1").toString(), dev.avTransport)

            val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
            val target = DlnaTarget(dev, http, scope) {}
            val media = RemoteMedia(
                "http://192.168.0.10:4000/m/abc/Movie.mkv", "video/x-matroska", "Filme & Cia", "T1 · E1", null,
                listOf(RemoteSub("http://192.168.0.10:4000/m/s1/sub.vtt", "http://192.168.0.10:4000/m/s2/sub.srt", "pt", "Português")),
            )
            target.load(media, 90_000, true)
            val deadline = System.currentTimeMillis() + 6000
            while (System.currentTimeMillis() < deadline && actions.none { it.first == "Seek" }) Thread.sleep(100)
            val names = actions.map { it.first }
            assertEquals(listOf("Stop", "SetAVTransportURI", "Play"), names.take(3))
            val set = actions.first { it.first == "SetAVTransportURI" }.second
            assertTrue(set, set.contains("<CurrentURI>http://192.168.0.10:4000/m/abc/Movie.mkv</CurrentURI>"))
            assertTrue(set, set.contains("&lt;dc:title&gt;Filme &amp;amp; Cia&lt;/dc:title&gt;"))
            assertTrue(set, set.contains("sec:CaptionInfoEx"))
            assertTrue(set, set.contains("http-get:*:video/x-matroska:DLNA.ORG_OP=01"))
            val seek = actions.first { it.first == "Seek" }.second
            assertTrue(seek, seek.contains("<Target>00:01:30</Target>"))
            assertEquals(42 * 60_000L, target.duration())
            assertTrue(target.isPlaying())
            assertTrue(target.position() in 65_000..70_000)

            target.pause()
            Thread.sleep(400)
            assertTrue(actions.any { it.first == "Pause" })
            target.stop()
            Thread.sleep(400)
            assertEquals("Stop", actions.last().first)
        } finally {
            tv.shutdown()
        }
    }

    private class FakeTv : RemoteTarget {
        override val name = "TV Fake"
        override val kind = CastKind.Dlna
        var pos = 0L; var playing = false; val log = mutableListOf<String>()
        override suspend fun load(media: RemoteMedia, startMs: Long, play: Boolean) { log += "load:$startMs:$play"; pos = startMs; playing = play }
        override fun play() { log += "play"; playing = true }
        override fun pause() { log += "pause"; playing = false }
        override fun seek(ms: Long) { log += "seek:$ms"; pos = ms }
        override fun position() = pos
        override fun duration() = 3_600_000L
        override fun isPlaying() = playing
        override fun isBuffering() = false
        override fun isEnded() = false
        override fun stop() { log += "stop" }
    }

    @Test
    fun playerRoutesControlsToTheTvAndComesBack() {
        val player = Graph.player
        var userChanges = 0
        player.onUserChange = { userChanges++ }
        player.debugUi { it.copy(mode = com.watchx.app.player.PlayMode.Exo, loading = false, duration = 3_600_000) }
        val tv = FakeTv()
        player.beginRemote(tv)
        assertEquals("TV Fake", player.ui.value.casting)
        runBlocking { tv.load(RemoteMedia("http://x/v.mp4", "video/mp4", "T", null, null, emptyList()), 120_000, true) }
        player.remoteLoaded()
        assertTrue(player.ui.value.castReady)
        assertTrue(player.isPlayingNow())
        assertEquals(120_000L, player.positionNow())
        player.pause(); player.seekTo(600_000); player.play()
        assertEquals(listOf("load:120000:true", "pause", "seek:600000", "play"), tv.log)
        assertEquals(3, userChanges)
        assertEquals(3_600_000L, player.durationNow())
        // Guest following the host: the TV is nudged to the host timeline.
        player.syncTo(900_000, false)
        assertTrue(tv.log.takeLast(2) == listOf("seek:900000", "pause"))
        player.endRemote(resume = true)
        assertEquals(null, player.ui.value.casting)
        assertEquals(null, player.remote)
    }
}
