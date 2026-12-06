package com.watchx.app.room

import com.watchx.app.core.RoomDraft
import com.watchx.app.core.Selection
import com.watchx.app.core.WxJson
import com.watchx.app.core.a
import com.watchx.app.core.jsonOf
import com.watchx.app.core.o
import com.watchx.app.core.s
import com.watchx.app.core.str
import com.watchx.app.core.strings
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import okhttp3.OkHttpClient
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test
import java.io.File
import java.net.ServerSocket
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.TimeUnit

/**
 * Runs the original WatchX web room code (tools/interop, Node) against the Kotlin port on a
 * local MQTT-over-WebSocket broker, in both directions (web host / Android host).
 */
class InteropTest {
    private val dir = File(System.getProperty("user.dir")).let { if (it.name == "app") it.parentFile else it }.resolve("tools/interop")
    private val procs = mutableListOf<Node>()
    private lateinit var brokerUrl: String
    private val http = OkHttpClient()

    class Node(cmd: List<String>, cwd: File) {
        val lines = CopyOnWriteArrayList<JsonObject>()
        private val p: Process = ProcessBuilder(cmd).directory(cwd).redirectError(ProcessBuilder.Redirect.INHERIT).start()
        init {
            Thread {
                p.inputStream.bufferedReader().forEachLine { l ->
                    runCatching { lines += WxJson.parseToJsonElement(l).jsonObject }
                }
            }.apply { isDaemon = true }.start()
        }
        fun send(o: JsonObject) { p.outputStream.write((o.toString() + "\n").toByteArray()); p.outputStream.flush() }
        fun await(what: String, timeoutMs: Long = 12_000, pred: (JsonObject) -> Boolean): JsonObject {
            val end = System.currentTimeMillis() + timeoutMs
            while (System.currentTimeMillis() < end) {
                lines.firstOrNull(pred)?.let { return it }
                Thread.sleep(50)
            }
            throw AssertionError("web peer never reported: $what\nlast lines: ${lines.takeLast(5)}")
        }
        fun kill() = p.destroy()
    }

    class MemProfile(override val name: String, override val broker: String) : RoomProfile {
        override var publicKey: String? = null
        override var privateKey: String? = null
        override var draft: RoomDraft? = null
        override fun saveKeys(publicKey: String, privateKey: String) { this.publicKey = publicKey; this.privateKey = privateKey }
        override fun saveRoomInfo(invite: String, name: String) {}
        override fun saveDraft(draft: RoomDraft?) { this.draft = draft }
    }

    private fun waitFor(what: String, timeoutMs: Long = 12_000, cond: () -> Boolean) {
        val end = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < end) { if (cond()) return; Thread.sleep(50) }
        throw AssertionError("android peer never reached: $what")
    }

    @Before
    fun setUp() {
        assumeTrue("interop harness not installed", dir.resolve("node_modules/aedes").exists())
        val port = ServerSocket(0).use { it.localPort }
        val broker = Node(listOf("node", "broker.mjs", port.toString()), dir).also { procs += it }
        broker.await("broker up") { it.s("type") == "broker" }
        brokerUrl = "ws://127.0.0.1:$port/mqtt"
    }

    @After
    fun tearDown() = procs.forEach { it.kill() }

    private val bunny = jsonOf(
        "media" to jsonOf("id" to "wx:bigbuckbunny", "type" to "movie", "name" to "Big Buck Bunny"),
        "source" to jsonOf("url" to "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8"),
        "videoId" to "wx:bigbuckbunny",
    )

    @Test
    fun webHost_androidGuest() {
        val web = Node(listOf("node", "peer.mjs", "host", brokerUrl, "WebHost"), dir).also { procs += it }
        val invite = web.await("invite") { it.s("type") == "invite" }
        val webId = invite.s("ownId")!!

        val room = Room(http)
        room.profile = MemProfile("Android", brokerUrl)
        val playbacks = CopyOnWriteArrayList<Triple<String?, Long, Boolean>>()
        room.onPlayback = { sel, pos, playing, _ -> playbacks += Triple(sel?.media?.name, pos, playing) }
        val signals = CopyOnWriteArrayList<JsonObject>()
        room.onSignal = { _, d -> signals += d }
        room.join(invite.s("encoded")!!, allowInsecure = true)

        waitFor("connected and welcomed") { room.state.value.let { it.connected && it.name == "Sala do Web" && it.peers.any { p -> p.name == "WebHost" } } }
        web.await("android in peers") { it.s("type") == "state" && "Android" in it.a("peers").strings() }

        web.send(jsonOf("cmd" to "choose", "selection" to bunny, "position" to 5000))
        waitFor("playback from web host") { playbacks.any { it.first == "Big Buck Bunny" && it.third && it.second >= 5000 } }
        assertEquals("Big Buck Bunny", room.state.value.selection?.media?.name)

        room.sendChat("olá do android")
        web.await("chat relayed by host") { it.s("type") == "state" && "olá do android" in it.a("chat").strings() }
        waitFor("chat echoed back") { room.state.value.chat.any { it.text == "olá do android" } }

        room.suggest(Selection.youtube("aqz-KE-bpKQ", "BBB no YouTube"))
        web.await("suggestion queued") { it.s("type") == "state" && "BBB no YouTube" in it.a("queue").strings() }
        waitFor("queue in android state") { room.state.value.queue.any { it.media.name == "BBB no YouTube" } }

        web.send(jsonOf("cmd" to "poll", "question" to "Qual?", "options" to listOf("Filme A", "Filme B")))
        waitFor("poll visible") { room.state.value.poll?.options == listOf("Filme A", "Filme B") }
        room.vote("Filme B")
        val ownId = room.state.value.ownId
        web.await("vote counted") { it.s("type") == "state" && it.o("poll")?.o("votes")?.get(ownId).str() == "Filme B" }

        web.send(jsonOf("cmd" to "pause", "position" to 42000))
        waitFor("paused by host") { playbacks.lastOrNull()?.let { !it.third && it.second in 41_000..43_000 } == true }

        web.send(jsonOf("cmd" to "call"))
        room.setCall(true, false)
        waitFor("web peer in call") { room.state.value.peers.any { it.id == webId && it.inCall } }
        web.await("android in call") { it.s("type") == "state" }
        Thread.sleep(800)
        room.signal(webId, jsonOf("type" to "offer", "sdp" to "v=0-android"))
        val sig = web.await("signal delivered") { it.s("type") == "signal" }
        assertEquals("v=0-android", sig.o("data")?.s("sdp"))
        web.send(jsonOf("cmd" to "signal", "target" to ownId, "data" to jsonOf("type" to "answer", "sdp" to "v=0-web")))
        waitFor("signal from web") { signals.any { it.s("sdp") == "v=0-web" } }

        room.leave()
        web.await("android left") { it.s("type") == "state" && "Android" !in it.a("peers").strings() }
    }

    @Test
    fun androidHost_webGuest() {
        val room = Room(http)
        room.profile = MemProfile("Android", brokerUrl)
        room.create("Sala do Android")
        waitFor("host connected") { room.state.value.connected && room.state.value.invite.isNotEmpty() }
        val encoded = room.state.value.invite
        assertTrue(Invite.parse(room.state.value.webLink.replace("wss", "ws"), allowInsecure = true).encoded == encoded)

        val web = Node(listOf("node", "peer.mjs", "guest", encoded, "WebGuest"), dir).also { procs += it }
        web.await("web sees room name") { it.s("type") == "state" && it.s("name") == "Sala do Android" && "Android" in it.a("peers").strings() }
        waitFor("web guest in peers") { room.state.value.peers.any { it.name == "WebGuest" } }
        waitFor("join system message") { room.state.value.chat.any { it.text == "WebGuest entrou na sala." } }

        room.choose(Selection.fromJson(bunny)!!, 3000)
        web.await("web follows playback") { it.s("type") == "playback" && it.s("selection") == "Big Buck Bunny" && it["playing"].toString() == "true" }

        web.send(jsonOf("cmd" to "chat", "text" to "oi do web"))
        waitFor("chat from web") { room.state.value.chat.any { it.text == "oi do web" && it.name == "WebGuest" } }
        web.await("chat broadcast") { it.s("type") == "state" && "oi do web" in it.a("chat").strings() }

        web.send(jsonOf("cmd" to "suggest", "selection" to bunny.let { JsonObject(it + ("media" to jsonOf("id" to "tt2", "type" to "movie", "name" to "Sintel"))) }))
        waitFor("queue from web") { room.state.value.queue.any { it.media.name == "Sintel" } }
        web.await("queue mirrored") { it.s("type") == "state" && "Sintel" in it.a("queue").strings() }

        room.createPoll("Hoje?", listOf("Sim", "Não"))
        web.await("poll mirrored") { it.s("type") == "state" && it.o("poll")?.a("options")?.strings() == listOf("Sim", "Não") }
        web.send(jsonOf("cmd" to "vote", "option" to "Sim"))
        waitFor("vote from web") { room.state.value.poll?.votes?.values?.contains("Sim") == true }

        room.leave()
        web.await("host left") { it.s("type") == "state" && it.s("status") == "Anfitrião saiu da sala" }
        TimeUnit.MILLISECONDS.sleep(200)
    }
}
