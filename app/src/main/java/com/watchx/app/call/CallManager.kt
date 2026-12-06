package com.watchx.app.call

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import com.watchx.app.core.Settings
import com.watchx.app.core.jsonOf
import com.watchx.app.core.n
import com.watchx.app.core.s
import com.watchx.app.room.Room
import com.watchx.app.room.RoomState
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.serialization.json.JsonObject
import org.webrtc.AudioSource
import org.webrtc.AudioTrack
import org.webrtc.DataChannel
import org.webrtc.IceCandidate
import org.webrtc.MediaConstraints
import org.webrtc.MediaStream
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.RtpReceiver
import org.webrtc.RtpTransceiver
import org.webrtc.SdpObserver
import org.webrtc.SessionDescription
import org.webrtc.audio.JavaAudioDeviceModule
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

data class CallState(
    val joined: Boolean = false,
    val muted: Boolean = false,
    val deafened: Boolean = false,
    val connections: Map<String, String> = emptyMap(),
    val speaking: Set<String> = emptySet(),
    val selfSpeaking: Boolean = false,
)

/** Voice chat mesh over WebRTC with signalling through the room (port of the web `De`). */
class CallManager(
    private val context: Context,
    private val room: Room,
    private val settings: () -> Settings,
    private val onError: (String) -> Unit,
) {
    private val exec = Executors.newSingleThreadScheduledExecutor { r -> Thread(r, "wx-call").apply { isDaemon = true } }
    private var factory: PeerConnectionFactory? = null
    private var adm: JavaAudioDeviceModule? = null
    private var source: AudioSource? = null
    private var track: AudioTrack? = null
    private var roomState = RoomState()
    private var statsTask: ScheduledFuture<*>? = null
    private var savedMode = AudioManager.MODE_NORMAL

    private class Link(val pc: PeerConnection) {
        val ice = mutableListOf<IceCandidate>()
        var offered = false
        var remote: AudioTrack? = null
        var state = "new"
    }

    private val links = HashMap<String, Link>()
    private val retries = HashMap<String, ScheduledFuture<*>>()

    private val _state = MutableStateFlow(CallState())
    val state: StateFlow<CallState> = _state.asStateFlow()

    private fun post(block: () -> Unit) {
        if (exec.isShutdown) return
        exec.execute { runCatching(block).onFailure { onError("Falha na chamada: " + (it.message ?: "erro")) } }
    }

    fun onSignal(from: String, data: JsonObject) = post { signal(from, data) }
    fun onPeerLeft(id: String) = post { remove(id); publish() }
    fun onRoomState(s: RoomState) = post {
        roomState = s
        if (!s.active && track != null) leaveNow() else reconcile()
    }

    private fun ensureFactory(): PeerConnectionFactory {
        factory?.let { return it }
        PeerConnectionFactory.initialize(PeerConnectionFactory.InitializationOptions.builder(context).createInitializationOptions())
        val module = JavaAudioDeviceModule.builder(context)
            .setUseHardwareAcousticEchoCanceler(true)
            .setUseHardwareNoiseSuppressor(true)
            .createAudioDeviceModule()
        adm = module
        return PeerConnectionFactory.builder().setAudioDeviceModule(module).createPeerConnectionFactory().also { factory = it }
    }

    fun join() = post {
        if (track != null) return@post
        val f = ensureFactory()
        val c = MediaConstraints().apply {
            mandatory += MediaConstraints.KeyValuePair("googEchoCancellation", "true")
            mandatory += MediaConstraints.KeyValuePair("googNoiseSuppression", "true")
            mandatory += MediaConstraints.KeyValuePair("googAutoGainControl", "true")
            mandatory += MediaConstraints.KeyValuePair("googHighpassFilter", "true")
        }
        source = f.createAudioSource(c)
        track = f.createAudioTrack("wx-mic", source).apply { setEnabled(true) }
        routeAudio(true)
        room.setCall(true, false)
        _state.update { it.copy(joined = true, muted = false) }
        statsTask = exec.scheduleAtFixedRate({ runCatching { pollStats() } }, 500, 450, TimeUnit.MILLISECONDS)
        reconcile()
    }

    fun toggleMute() = post {
        val t = track ?: return@post
        val mute = !_state.value.muted
        t.setEnabled(!mute)
        room.setCall(true, mute)
        _state.update { it.copy(muted = mute) }
    }

    fun toggleDeafen() = post {
        val d = !_state.value.deafened
        links.values.forEach { it.remote?.setEnabled(!d) }
        _state.update { it.copy(deafened = d) }
    }

    fun setSpeaker(on: Boolean) = post {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        @Suppress("DEPRECATION")
        am.isSpeakerphoneOn = on
    }

    fun leave() = post { leaveNow() }

    private fun leaveNow() {
        retries.values.forEach { it.cancel(false) }
        retries.clear()
        statsTask?.cancel(false); statsTask = null
        links.keys.toList().forEach { remove(it) }
        track?.dispose(); track = null
        source?.dispose(); source = null
        routeAudio(false)
        if (roomState.active) room.setCall(false, false)
        _state.value = CallState()
    }

    private fun iceServers(): List<PeerConnection.IceServer> {
        val s = settings()
        val list = mutableListOf(
            PeerConnection.IceServer.builder(listOf("stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302")).createIceServer()
        )
        if (s.turnUrl.isNotBlank()) {
            list += PeerConnection.IceServer.builder(s.turnUrl.trim())
                .setUsername(s.turnUser).setPassword(s.turnPassword).createIceServer()
        }
        return list
    }

    private fun ensure(id: String): Link {
        links[id]?.let { return it }
        val f = ensureFactory()
        val config = PeerConnection.RTCConfiguration(iceServers()).apply {
            sdpSemantics = PeerConnection.SdpSemantics.UNIFIED_PLAN
            continualGatheringPolicy = PeerConnection.ContinualGatheringPolicy.GATHER_CONTINUALLY
        }
        lateinit var link: Link
        val observer = object : PeerConnection.Observer {
            override fun onIceCandidate(c: IceCandidate) {
                room.signal(id, jsonOf("type" to "ice", "candidate" to c.sdp, "sdpMid" to c.sdpMid, "sdpMLineIndex" to c.sdpMLineIndex))
            }
            override fun onTrack(transceiver: RtpTransceiver) {
                val t = transceiver.receiver.track() as? AudioTrack ?: return
                post { link.remote = t; t.setEnabled(!_state.value.deafened) }
            }
            override fun onConnectionChange(newState: PeerConnection.PeerConnectionState) = post {
                link.state = newState.name.lowercase(); publish()
            }
            override fun onIceConnectionChange(s: PeerConnection.IceConnectionState) = post {
                if (s == PeerConnection.IceConnectionState.FAILED && links[id] === link) {
                    remove(id)
                    onError("O áudio caiu. Tentando reconectar; redes restritas podem precisar de TURN.")
                    retries[id] = exec.schedule({ retries.remove(id); if (track != null) reconcile() }, 15, TimeUnit.SECONDS)
                    publish()
                }
            }
            override fun onSignalingChange(s: PeerConnection.SignalingState) {}
            override fun onIceConnectionReceivingChange(b: Boolean) {}
            override fun onIceGatheringChange(s: PeerConnection.IceGatheringState) {}
            override fun onIceCandidatesRemoved(c: Array<out IceCandidate>) {}
            override fun onAddStream(s: MediaStream) {}
            override fun onRemoveStream(s: MediaStream) {}
            override fun onDataChannel(d: DataChannel) {}
            override fun onRenegotiationNeeded() {}
            override fun onAddTrack(r: RtpReceiver, s: Array<out MediaStream>) {}
        }
        val pc = f.createPeerConnection(config, observer) ?: error("Não foi possível iniciar a chamada.")
        link = Link(pc)
        links[id] = link
        track?.let { pc.addTrack(it, listOf("wx-voice")) }
        return link
    }

    private fun reconcile() {
        if (track == null) return
        val own = roomState.ownId
        roomState.peers.forEach { p ->
            if (p.id == own) return@forEach
            if (!p.inCall) { remove(p.id); return@forEach }
            if (retries.containsKey(p.id)) return@forEach
            val l = ensure(p.id)
            if (own < p.id && !l.offered) {
                l.offered = true
                l.pc.createOffer(sdp(onCreate = { desc ->
                    l.pc.setLocalDescription(sdp(onSet = { room.signal(p.id, jsonOf("type" to "offer", "sdp" to desc.description)) }), desc)
                }, onFail = { l.offered = false; onError("Não foi possível iniciar a chamada.") }), MediaConstraints())
            }
        }
        val ids = roomState.peers.map { it.id }.toSet()
        links.keys.filter { it !in ids }.forEach { remove(it) }
        publish()
    }

    private fun signal(from: String, data: JsonObject) {
        if (track == null) return
        val l = ensure(from)
        when (data.s("type")) {
            "ice" -> {
                val c = IceCandidate(data.s("sdpMid") ?: "0", data.n("sdpMLineIndex")?.toInt() ?: 0, data.s("candidate") ?: return)
                if (l.pc.remoteDescription != null) l.pc.addIceCandidate(c) else l.ice += c
            }
            "offer" -> {
                val desc = SessionDescription(SessionDescription.Type.OFFER, data.s("sdp") ?: return)
                l.pc.setRemoteDescription(sdp(onSet = {
                    post {
                        l.ice.forEach { l.pc.addIceCandidate(it) }; l.ice.clear()
                        l.pc.createAnswer(sdp(onCreate = { ans ->
                            l.pc.setLocalDescription(sdp(onSet = { room.signal(from, jsonOf("type" to "answer", "sdp" to ans.description)) }), ans)
                        }), MediaConstraints())
                    }
                }), desc)
            }
            "answer" -> {
                val desc = SessionDescription(SessionDescription.Type.ANSWER, data.s("sdp") ?: return)
                l.pc.setRemoteDescription(sdp(onSet = { post { l.ice.forEach { l.pc.addIceCandidate(it) }; l.ice.clear() } }), desc)
            }
        }
    }

    private fun remove(id: String) {
        retries.remove(id)?.cancel(false)
        links.remove(id)?.let { runCatching { it.pc.dispose() } }
    }

    private fun publish() {
        _state.update { s -> s.copy(connections = links.mapValues { it.value.state }) }
    }

    private fun pollStats() {
        val speaking = java.util.concurrent.ConcurrentHashMap.newKeySet<String>()
        var self = false
        val pending = java.util.concurrent.CountDownLatch(links.size)
        links.forEach { (id, l) ->
            l.pc.getStats { report ->
                report.statsMap.values.forEach { st ->
                    val level = (st.members["audioLevel"] as? Number)?.toDouble() ?: 0.0
                    if (st.type == "inbound-rtp" && level > 0.04) speaking += id
                    if (st.type == "media-source" && level > 0.04) self = true
                }
                pending.countDown()
            }
        }
        pending.await(400, TimeUnit.MILLISECONDS)
        val muted = _state.value.muted
        _state.update { it.copy(speaking = speaking.toSet(), selfSpeaking = self && !muted) }
    }

    private fun routeAudio(on: Boolean) {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (on) {
            savedMode = am.mode
            am.mode = AudioManager.MODE_IN_COMMUNICATION
            val outputs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            val headset = outputs.any {
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET || it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                    it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO || it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                    it.type == AudioDeviceInfo.TYPE_USB_HEADSET || (Build.VERSION.SDK_INT >= 31 && it.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
            }
            if (Build.VERSION.SDK_INT >= 31) {
                val target = am.availableCommunicationDevices.firstOrNull {
                    it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO || it.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                        it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET || it.type == AudioDeviceInfo.TYPE_USB_HEADSET
                } ?: am.availableCommunicationDevices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
                target?.let { am.setCommunicationDevice(it) }
            } else {
                @Suppress("DEPRECATION")
                am.isSpeakerphoneOn = !headset
            }
        } else {
            if (Build.VERSION.SDK_INT >= 31) am.clearCommunicationDevice()
            @Suppress("DEPRECATION")
            am.isSpeakerphoneOn = false
            am.mode = savedMode
        }
    }

    private fun sdp(
        onCreate: (SessionDescription) -> Unit = {},
        onSet: () -> Unit = {},
        onFail: () -> Unit = {},
    ) = object : SdpObserver {
        override fun onCreateSuccess(d: SessionDescription) = post { onCreate(d) }
        override fun onSetSuccess() = post { onSet() }
        override fun onCreateFailure(e: String?) = post { onFail() }
        override fun onSetFailure(e: String?) = post { onFail(); onError("Falha ao conectar o áudio. Confira a rede ou configure TURN.") }
    }
}
