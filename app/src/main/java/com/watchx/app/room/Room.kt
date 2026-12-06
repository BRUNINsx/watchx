package com.watchx.app.room

import com.watchx.app.core.ChatMessage
import com.watchx.app.core.Poll
import com.watchx.app.core.RoomDraft
import com.watchx.app.core.Selection
import com.watchx.app.core.UserError
import com.watchx.app.core.WxJson
import com.watchx.app.core.a
import com.watchx.app.core.bool
import com.watchx.app.core.jsonOf
import com.watchx.app.core.n
import com.watchx.app.core.o
import com.watchx.app.core.obj
import com.watchx.app.core.randomId
import com.watchx.app.core.s
import com.watchx.app.core.str
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.decodeFromJsonElement
import kotlinx.serialization.json.encodeToJsonElement
import okhttp3.OkHttpClient
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

/** What the room needs from the active profile. */
interface RoomProfile {
    val name: String
    val broker: String
    val publicKey: String?
    val privateKey: String?
    val draft: RoomDraft?
    fun saveKeys(publicKey: String, privateKey: String)
    fun saveRoomInfo(invite: String, name: String)
    fun saveDraft(draft: RoomDraft?)
}

data class Peer(val id: String, val name: String, val inCall: Boolean, val muted: Boolean, val lastSeen: Long)

data class RoomState(
    val active: Boolean = false,
    val connected: Boolean = false,
    val name: String = "Minha sala",
    val status: String = "Desconectado",
    val isHost: Boolean = false,
    val hostOnline: Boolean = false,
    val ownId: String = "",
    val shortId: String = "",
    val peers: List<Peer> = emptyList(),
    val chat: List<ChatMessage> = emptyList(),
    val queue: List<Selection> = emptyList(),
    val poll: Poll? = null,
    val selection: Selection? = null,
    val playing: Boolean = false,
    val position: Long = 0,
    val inCall: Boolean = false,
    val muted: Boolean = false,
    val invite: String = "",
    val webLink: String = "",
    val hostId: String = "",
    val appLink: String = "",
)

/** Position that advances by itself while playing (port of the web `P` timeline). */
class Timeline(private val clock: () -> Long = { System.nanoTime() / 1_000_000 }) {
    private var value = 0.0
    var playing = false; private set
    private var at = clock()
    val position: Double get() = value + if (playing) maxOf(0L, clock() - at).toDouble() else 0.0
    fun update(pos: Double, play: Boolean) {
        value = if (pos.isFinite()) maxOf(0.0, pos) else 0.0
        at = clock(); playing = play
    }
}

/** NTP-like offset estimate against the host clock (port of `Te`). */
class ClockSync {
    private data class Sample(val rtt: Double, val offset: Double)
    private var samples = listOf<Sample>()
    private var offset = 0.0
    var calibrated = false; private set
    fun sample(sent: Double, received: Double, hostTime: Double) {
        val rtt = received - sent
        if (!(sent.isFinite() && received.isFinite() && hostTime.isFinite()) || rtt < 0 || rtt > 10_000) return
        samples = (samples + Sample(rtt, hostTime - sent - rtt / 2)).takeLast(8)
        offset = samples.minBy { it.rtt }.offset
        calibrated = true
    }
    fun elapsed(hostAt: Double, now: Double): Double =
        if (calibrated && hostAt.isFinite()) (now + offset - hostAt).coerceIn(0.0, 10_000.0) else 0.0
    fun reset() { samples = emptyList(); offset = 0.0; calibrated = false }
}

/**
 * Host-authoritative watch party room, protocol-compatible with WatchX web (rooms are
 * end-to-end encrypted on a public MQTT broker). All state lives on one event thread.
 */
class Room(private val http: OkHttpClient, private val now: () -> Long = System::currentTimeMillis) {
    private val loop = Executors.newSingleThreadScheduledExecutor { r -> Thread(r, "wx-room").apply { isDaemon = true } }

    var profile: RoomProfile? = null
    private var identity: Identity? = null
    private var invite: Invite? = null
    private var wire: MqttWire? = null
    private var envelope: Envelope? = null
    private var ticker: ScheduledFuture<*>? = null
    private var revision = 0.0
    private var applied = -1.0
    private val clock = ClockSync()
    private val timeline = Timeline()
    private var appliedAt = Double.NEGATIVE_INFINITY
    private var hostSeen = 0L
    private var joinedAt = 0L
    private var generation = 0
    private val requests = LinkedHashSet<String>()
    private var connected = false
    private var name = "Minha sala"
    private var status = "Desconectado"
    private var selection: Selection? = null
    private var poll: Poll? = null
    private var queue = mutableListOf<Selection>()
    private val peers = LinkedHashMap<String, Peer>()
    private var chat = mutableListOf<ChatMessage>()
    private var inCall = false
    private var muted = false

    var onPlayback: (Selection?, Long, Boolean, Boolean) -> Unit = { _, _, _, _ -> }
    var onSignal: (String, JsonObject) -> Unit = { _, _ -> }
    var onPeerLeft: (String) -> Unit = {}
    var onError: (String) -> Unit = {}
    var onChat: (ChatMessage) -> Unit = {}
    /** Returns (positionMs, playing) of the local player if it is showing the room selection. */
    var localPlayback: (Selection?) -> Pair<Long, Boolean>? = { null }

    private val _state = MutableStateFlow(RoomState())
    val state: StateFlow<RoomState> = _state.asStateFlow()

    val active get() = invite != null
    private val ownId get() = identity?.id ?: ""
    private val isHost get() = identity != null && invite?.host == identity?.publicText
    private val hostOnline get() = isHost || now() - hostSeen < 22_000

    fun post(block: () -> Unit) {
        if (loop.isShutdown) return
        loop.execute { runCatching(block).onFailure { onError(it.message ?: "Erro na sala.") } }
    }

    private fun update() {
        val inv = invite
        _state.value = RoomState(
            active = inv != null, connected = connected, name = name, status = status, isHost = isHost,
            hostOnline = hostOnline, ownId = ownId, shortId = inv?.shortId ?: "", peers = peers.values.toList(),
            chat = chat.toList(), queue = queue.toList(), poll = poll, selection = selection,
            playing = timeline.playing, position = timeline.position.toLong(), inCall = inCall, muted = muted,
            invite = inv?.encoded ?: "", webLink = inv?.webLink ?: "",
            hostId = inv?.let { runCatching { Identity.idOf(it.host) }.getOrNull() } ?: "", appLink = inv?.appLink ?: "",
        )
    }

    private fun loadIdentity(p: RoomProfile): Identity {
        val (id, fresh) = Identity.load(p.publicKey, p.privateKey)
        fresh?.let { (pub, priv) -> p.saveKeys(pub, priv) }
        identity = id
        return id
    }

    fun create(roomName: String, then: () -> Unit = {}) = post {
        val p = profile ?: throw UserError("Crie um perfil primeiro.")
        val id = loadIdentity(p)
        enter(Invite.create(id.publicText, p.broker), roomName.trim().take(80).ifEmpty { "Sala de " + p.name })
        then()
    }

    fun join(text: String, allowInsecure: Boolean = false, then: () -> Unit = {}) = post {
        val p = profile ?: throw UserError("Crie um perfil primeiro.")
        val inv = Invite.parse(text, allowInsecure)
        val id = loadIdentity(p)
        val draft = p.draft?.takeIf { inv.host == id.publicText && it.invite == inv.encoded }
        enter(inv, draft?.name ?: if (inv.host == id.publicText) "Sala de " + p.name else "Entrando na sala…")
        if (draft != null) {
            selection = draft.selection?.let { Selection.fromJson(it) }
            timeline.update(draft.position, false)
            poll = draft.poll
            queue = draft.queue.mapNotNull { Selection.fromJson(it) }.toMutableList()
            chat = draft.chat.toMutableList()
            revision++
            onPlayback(selection, timeline.position.toLong(), false, true)
            if (connected) snapshot(false)
            update()
        }
        then()
    }

    private fun enter(inv: Invite, roomName: String) {
        leaveNow()
        val gen = ++generation
        val p = profile!!
        invite = inv
        name = roomName
        val env = Envelope(inv, identity!!, now)
        envelope = env
        joinedAt = now()
        hostSeen = 0
        revision = if (isHost) now().toDouble() else 0.0
        applied = -1.0
        clock.reset()
        appliedAt = Double.NEGATIVE_INFINITY
        peers[ownId] = Peer(ownId, p.name, false, false, now())
        p.saveRoomInfo("watchx://join/" + inv.encoded, roomName)
        val will = env.seal(jsonOf("kind" to "bye"))
        val w = MqttWire(
            http, inv.broker, inv.topic, will,
            receive = { _, payload, retained -> post { if (gen == generation) receive(payload, retained) } },
            status = { ok, text ->
                post {
                    if (gen != generation) return@post
                    connected = ok; status = text
                    if (ok) {
                        hello(true)
                        send(jsonOf("kind" to "ping", "sent" to now()))
                        if (isHost) snapshot()
                    }
                    update()
                }
            },
        )
        wire = w
        w.start()
        var i = 0
        ticker = loop.scheduleAtFixedRate({
            runCatching {
                if (gen != generation) return@runCatching
                i++
                if (connected) {
                    if (i % 5 == 0) hello()
                    if (isHost) snapshot(true, i % 5 == 0)
                    else if (i <= 3 || i % 10 == 0) send(jsonOf("kind" to "ping", "sent" to now()))
                }
                peers.values.toList().forEach { e ->
                    if (e.id != ownId && now() - e.lastSeen > 30_000) { peers.remove(e.id); onPeerLeft(e.id) }
                }
                if (!isHost && now() - joinedAt > 18_000 && !hostOnline) status = "Anfitrião desconectado"
                update()
            }
        }, 1, 1, TimeUnit.SECONDS)
        update()
    }

    private fun send(event: JsonObject, sub: String = "events", retain: Boolean = false) {
        val env = envelope ?: return
        val w = wire ?: return
        runCatching { w.publish(sub, env.seal(event), retain) }.onFailure { onError("Não foi possível enviar. Tente novamente.") }
    }

    private fun hello(joined: Boolean = false) {
        send(jsonOf("kind" to "hello", "name" to (profile?.name ?: "Convidado"), "inCall" to inCall, "muted" to muted, "joined" to joined))
    }

    fun refreshName() = post {
        val p = profile ?: return@post
        peers[ownId]?.let { peers[ownId] = it.copy(name = p.name) }
        hello(); update()
    }

    private fun receive(bytes: ByteArray, retained: Boolean) {
        val opened = envelope?.open(bytes, retained) ?: return
        if (opened.sender == ownId) return
        val r = opened.event
        val fromHost = opened.publicKey == invite?.host
        if (fromHost) hostSeen = now()
        val known = peers[opened.sender]
        when (r.s("kind")) {
            "hello" -> {
                val e = Peer(opened.sender, (r.s("name") ?: "Convidado").take(30), r["inCall"].bool(), r["muted"].bool(), now())
                peers[e.id] = e
                if (isHost && (known == null || r["joined"].bool())) {
                    send(jsonOf("kind" to "welcome", "target" to e.id, "messages" to WxJson.encodeToJsonElement(chat.takeLast(60))))
                    snapshot()
                    hello()
                    if (known == null) system(e.name + " entrou na sala.")
                }
                if (known?.inCall == true && !e.inCall) onPeerLeft(e.id)
                update(); return
            }
            "bye" -> {
                val left = peers.remove(opened.sender)
                onPeerLeft(opened.sender)
                if (fromHost) { hostSeen = 0; status = "Anfitrião saiu da sala" }
                else if (left != null && isHost) system(left.name + " saiu da sala.")
                update(); return
            }
            "ping" -> {
                if (isHost) send(jsonOf("kind" to "pong", "target" to opened.sender, "sent" to r["sent"], "hostTime" to now()))
                return
            }
            "pong" -> {
                if (fromHost && r.s("target") == ownId) clock.sample(r.n("sent") ?: Double.NaN, now().toDouble(), r.n("hostTime") ?: Double.NaN)
                return
            }
            "signal" -> {
                if (r.s("target") == ownId && known?.inCall == true && inCall) r.o("data")?.let { onSignal(opened.sender, it) }
                return
            }
            "state" -> {
                if (!fromHost || isHost) return
                val rev = r.n("revision") ?: return
                val at = r.n("at") ?: Double.NaN
                if (!rev.isFinite() || rev < applied || (rev == applied && !(at > appliedAt))) return
                applied = rev
                appliedAt = at
                name = (r.s("name") ?: "Sala WatchX").take(80)
                profile?.let { p -> invite?.let { p.saveRoomInfo("watchx://join/" + it.encoded, name) } }
                val sel = r.o("selection")?.takeIf { it.o("media") != null && it.o("source") != null }?.let { Selection.fromJson(it) }
                val changed = selection?.key != sel?.key
                selection = sel
                val playing = r["playing"].bool()
                val pos = maxOf(0.0, r.n("position") ?: 0.0) + if (playing) clock.elapsed(at, now().toDouble()) else 0.0
                timeline.update(pos, playing)
                poll = r.o("poll")?.takeIf { it.a("options") != null && it.o("votes") != null }
                    ?.let { runCatching { WxJson.decodeFromJsonElement<Poll>(it) }.getOrNull() }
                queue = (r.a("queue")?.mapNotNull { Selection.fromJson(it) } ?: emptyList()).take(30).toMutableList()
                known?.let { peers[it.id] = it.copy(lastSeen = now()) }
                status = "Conectado"
                onPlayback(sel, pos.toLong(), playing, changed)
                update(); return
            }
            "welcome" -> {
                if (fromHost && r.s("target") == ownId) {
                    r.a("messages")?.takeLast(60)?.forEach { addChat(it.obj()) }
                    hello(); update()
                }
                return
            }
            "chat" -> {
                if (fromHost) { addChat(r.o("message"), notify = true); update() }
                return
            }
        }
        val request = r.s("request")
        if (!isHost || known == null || request == null || request in requests) return
        requests += request
        if (requests.size > 1024) requests.remove(requests.first())
        when (r.s("kind")) {
            "chat_request" -> {
                val text = (r.s("text") ?: "").trim().take(1500)
                if (text.isNotEmpty()) broadcast(ChatMessage(request, known.id, known.name, text, now()))
            }
            "queue_request" -> {
                val sel = Selection.fromJson(r["selection"]) ?: return
                if (queue.size < 30 && queue.none { it.key == sel.key }) {
                    queue += sel; revision++; snapshot()
                    system(known.name + " sugeriu " + sel.media.name + ".")
                }
            }
            "vote" -> applyVote(known.id, r["option"].str())
        }
    }

    private fun addChat(o: JsonObject?, notify: Boolean = false) {
        if (o == null) return
        val id = o.s("id") ?: return
        val text = o["text"].str() ?: return
        if (chat.any { it.id == id }) return
        val m = ChatMessage(id, o.s("sender") ?: "", (o.s("name") ?: "Convidado").take(30), text.take(1500), o.n("time")?.toLong() ?: now(), o["system"].bool())
        chat.add(m)
        if (chat.size > 100) chat = chat.takeLast(100).toMutableList()
        if (notify && m.sender != ownId) onChat(m)
    }

    private fun addChat(m: ChatMessage) = addChat(WxJson.encodeToJsonElement(m).obj())

    private fun broadcast(m: ChatMessage) {
        addChat(m)
        send(jsonOf("kind" to "chat", "message" to WxJson.encodeToJsonElement(m)))
        update()
    }

    private fun system(text: String) = broadcast(ChatMessage(randomId(), ownId, "WatchX", text, now(), true))

    private fun snapshot(useLocal: Boolean = true, persist: Boolean = true) {
        if (!isHost) return
        if (useLocal) {
            localPlayback(selection)?.let { (pos, play) -> timeline.update(maxOf(0L, pos).toDouble(), play) }
        }
        val inv = invite ?: return
        if (persist) profile?.saveDraft(
            RoomDraft(inv.encoded, name, selection?.toWebJson(), timeline.position, poll, queue.map { it.toWebJson() }, chat.toList())
        )
        revision++
        send(
            jsonOf(
                "kind" to "state", "revision" to revision, "name" to name,
                "selection" to selection?.toWebJson(), "position" to timeline.position,
                "playing" to timeline.playing, "at" to now(),
                "poll" to poll?.let { WxJson.encodeToJsonElement(it) },
                "queue" to JsonArray(queue.map { it.toWebJson() }),
            ).let { if (selection == null) it.plus("selection" to kotlinx.serialization.json.JsonNull) else it },
            "state", true,
        )
    }

    private fun JsonObject.plus(p: Pair<String, kotlinx.serialization.json.JsonElement>) = JsonObject(toMutableMap().apply { put(p.first, p.second) })

    fun sendChat(text: String) = post {
        val t = text.trim().take(1500)
        if (t.isEmpty()) return@post
        if (!connected || !hostOnline) { onError("Aguarde a conexão com a sala."); return@post }
        val id = randomId()
        if (isHost) broadcast(ChatMessage(id, ownId, profile?.name ?: "Anfitrião", t, now()))
        else send(jsonOf("kind" to "chat_request", "request" to id, "text" to t))
    }

    /** Host: play this now. Guest: suggest it to the queue. */
    fun choose(sel: Selection, position: Long = 0) = post {
        if (!isHost) { suggestNow(sel); return@post }
        selection = sel
        timeline.update(position.toDouble(), true)
        revision++
        onPlayback(sel, position, true, true)
        snapshot(false)
        update()
    }

    fun stopPlayback() = post {
        if (!isHost) return@post
        selection = null
        timeline.update(0.0, false)
        revision++
        snapshot(false)
        update()
    }

    /** Host player changed (play/pause/seek): broadcast fresh state. */
    fun playbackChanged() = post { if (isHost) { revision++; snapshot() } }

    fun suggest(sel: Selection) = post { suggestNow(sel) }

    private fun suggestNow(sel: Selection) {
        if (!connected || !hostOnline) { onError("Aguarde a conexão com a sala."); return }
        if (isHost) {
            if (queue.size < 30 && queue.none { it.key == sel.key }) { queue += sel; revision++; snapshot(); update() }
        } else send(jsonOf("kind" to "queue_request", "request" to randomId(), "selection" to sel.toWebJson()))
    }

    fun removeSuggestion(index: Int) = post {
        if (isHost && index in queue.indices) { queue.removeAt(index); revision++; snapshot(); update() }
    }

    fun createPoll(question: String, options: List<String>) = post {
        if (!isHost) return@post
        val opts = options.map { it.trim().take(100) }.filter { it.isNotEmpty() }.distinct().take(8)
        if (opts.size < 2) throw UserError("Adicione duas opções diferentes.")
        poll = Poll(randomId(), question.trim().take(160).ifEmpty { "O que vamos assistir?" }, opts, emptyMap(), false)
        revision++; snapshot(); update()
    }

    fun vote(option: String) = post {
        if (isHost) applyVote(ownId, option) else send(jsonOf("kind" to "vote", "request" to randomId(), "option" to option))
    }

    private fun applyVote(peer: String, option: String?) {
        val p = poll ?: return
        if (p.closed || option == null || option !in p.options) return
        poll = p.copy(votes = p.votes + (peer to option))
        revision++; snapshot(); update()
    }

    fun closePoll() = post {
        val p = poll ?: return@post
        if (!isHost) return@post
        poll = p.copy(closed = true); revision++; snapshot(); update()
    }

    fun setCall(on: Boolean, mute: Boolean) = post {
        inCall = on; muted = mute
        peers[ownId]?.let { peers[ownId] = it.copy(inCall = on, muted = mute) }
        hello(); update()
    }

    fun signal(target: String, data: JsonObject) = post { send(jsonOf("kind" to "signal", "target" to target, "data" to data)) }

    fun leave() = post { leaveNow() }

    private fun leaveNow() {
        val w = wire
        val env = envelope
        val host = isHost
        if (w != null && env != null && connected) {
            runCatching {
                w.publish("events", env.seal(jsonOf("kind" to "bye")))
                if (host) w.publish("state", ByteArray(0), true)
            }
            loop.schedule({ w.stop() }, 150, TimeUnit.MILLISECONDS)
        } else w?.stop()
        generation++
        ticker?.cancel(false); ticker = null
        wire = null; envelope = null; invite = null
        connected = false; status = "Desconectado"
        selection = null; timeline.update(0.0, false)
        poll = null; queue = mutableListOf(); peers.clear(); chat = mutableListOf(); requests.clear()
        inCall = false; muted = false
        update()
    }

    /** Current state snapshot read on the room thread (for the call manager). */
    fun peersSnapshot(): List<Peer> = _state.value.peers
}
