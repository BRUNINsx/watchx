package com.watchx.app.cast

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Parcelable
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.SessionManagerListener
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.watchx.app.core.Settings
import com.watchx.app.player.PlayMode
import com.watchx.app.player.PlayerController
import com.watchx.app.torrent.TorrentEngine
import com.watchx.app.ui.screens.episodeLabel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import java.util.concurrent.ConcurrentHashMap

data class CastDevice(val id: String, val name: String, val kind: CastKind, val detail: String)
data class CastConn(val device: CastDevice? = null, val connecting: Boolean = false)

/** Finds Chromecasts and DLNA TVs, connects the player to them and hands videos to other apps. */
@UnstableApi
class CastManager(
    private val context: Context,
    private val http: OkHttpClient,
    private val player: PlayerController,
    torrent: () -> TorrentEngine,
    private val scope: CoroutineScope,
    private val settings: () -> Settings,
    private val toast: (String, Boolean) -> Unit,
) {
    val server = StreamServer(context, http, torrent)

    private val _devices = MutableStateFlow<List<CastDevice>>(emptyList())
    val devices: StateFlow<List<CastDevice>> = _devices.asStateFlow()
    private val _scanning = MutableStateFlow(false)
    val scanning: StateFlow<Boolean> = _scanning.asStateFlow()
    private val _conn = MutableStateFlow(CastConn())
    val conn: StateFlow<CastConn> = _conn.asStateFlow()

    private val dlna = ConcurrentHashMap<String, DlnaDevice>()
    private var dlnaJob: Job? = null
    private var current: RemoteTarget? = null
    private var pushJob: Job? = null
    private var pendingCast: CastDevice? = null

    // ---- Google Cast ------------------------------------------------------------------------

    private val castContext: CastContext? by lazy {
        runCatching {
            if (GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) != ConnectionResult.SUCCESS) null
            else @Suppress("DEPRECATION") CastContext.getSharedInstance(context).also {
                it.sessionManager.addSessionManagerListener(sessionListener, CastSession::class.java)
            }
        }.getOrNull()
    }
    private val router: MediaRouter? by lazy { runCatching { MediaRouter.getInstance(context) }.getOrNull() }
    private val selector by lazy {
        MediaRouteSelector.Builder()
            .addControlCategory(CastMediaControlIntent.categoryForCast(CastMediaControlIntent.DEFAULT_MEDIA_RECEIVER_APPLICATION_ID))
            .build()
    }
    private val routerCallback = object : MediaRouter.Callback() {
        override fun onRouteAdded(router: MediaRouter, route: MediaRouter.RouteInfo) = publish()
        override fun onRouteRemoved(router: MediaRouter, route: MediaRouter.RouteInfo) = publish()
        override fun onRouteChanged(router: MediaRouter, route: MediaRouter.RouteInfo) = publish()
    }

    private val sessionListener = object : SessionManagerListener<CastSession> {
        override fun onSessionStarting(session: CastSession) {}
        override fun onSessionStarted(session: CastSession, sessionId: String) {
            val dev = pendingCast ?: CastDevice("cast", session.castDevice?.friendlyName ?: "Chromecast", CastKind.Chromecast, "Chromecast")
            pendingCast = null
            attach(ChromecastTarget(session, dev.name) { player.remoteChanged() }, dev)
        }
        override fun onSessionStartFailed(session: CastSession, error: Int) {
            pendingCast = null
            _conn.value = CastConn()
            toast("Não foi possível conectar ao Chromecast.", true)
        }
        override fun onSessionEnding(session: CastSession) {}
        override fun onSessionEnded(session: CastSession, error: Int) {
            if (current?.kind == CastKind.Chromecast) detach(resume = true)
        }
        override fun onSessionResuming(session: CastSession, sessionId: String) {}
        override fun onSessionResumed(session: CastSession, wasSuspended: Boolean) { adoptCast(session) }
        override fun onSessionResumeFailed(session: CastSession, error: Int) {}
        override fun onSessionSuspended(session: CastSession, reason: Int) {}
    }

    private fun castRoutes(): List<CastDevice> {
        val r = router ?: return emptyList()
        return r.routes.filter { !it.isDefaultOrBluetooth && it.isEnabled && it.matchesSelector(selector) }.map {
            CastDevice("cast:" + it.id, it.name, CastKind.Chromecast, it.description?.takeIf { d -> d.isNotBlank() } ?: "Chromecast")
        }
    }

    private fun publish() {
        val list = castRoutes() + dlna.values.sortedBy { it.name }.map { CastDevice("dlna:" + it.location, it.name, CastKind.Dlna, it.model.ifBlank { "Smart TV" }) }
        _devices.value = list.distinctBy { it.id }
    }

    // ---- Picking the TV back up ----------------------------------------------------------------

    /** A TV that was already playing was found again. [tag] says which WatchX video it plays, if known. */
    var onAdopt: (RemoteTarget, String?) -> Unit = { t, _ -> player.beginRemote(t) }
    private val prefs by lazy { context.getSharedPreferences("cast", Context.MODE_PRIVATE) }

    /**
     * Call at app start: starts the Cast framework so a Chromecast session that outlived the app is resumed,
     * and checks whether the last Smart TV is still playing what WatchX sent it.
     */
    fun warmUp() {
        val cc = castContext ?: run { restoreDlna(); return }
        cc.sessionManager.currentCastSession?.takeIf { it.isConnected }?.let { adoptCast(it) }
        // Let the framework see the Chromecast for a while so it can resume the session.
        if (!_scanning.value) runCatching { router?.addCallback(selector, routerCallback, MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY) }
        scope.launch { delay(20_000); if (!_scanning.value) runCatching { router?.removeCallback(routerCallback) } }
        restoreDlna()
    }

    private var adopting = false

    private fun adoptCast(session: CastSession) {
        if (current != null || adopting) return
        adopting = true
        scope.launch {
            val name = session.castDevice?.friendlyName ?: "Chromecast"
            val t = ChromecastTarget(session, name) { player.remoteChanged() }
            // Right after resuming, the TV's status may not have arrived yet.
            runCatching { session.remoteMediaClient?.requestStatus() }
            for (i in 0 until 24) { if (t.hasStatus()) break; delay(250) }
            t.sync()
            adopting = false
            if (current != null || !session.isConnected) return@launch
            adopt(t, CastDevice("cast", name, CastKind.Chromecast, "Chromecast"), if (t.hasMedia()) t.nowPlayingTag() else null)
        }
    }

    private fun adopt(t: RemoteTarget, dev: CastDevice, tag: String?) {
        current = t
        _conn.value = CastConn(dev, connecting = false)
        if (t.kind == CastKind.Dlna) CastService.start(context)
        onAdopt(t, tag)
    }

    private fun restoreDlna() {
        val loc = prefs.getString("dlna_location", null) ?: return
        val url = prefs.getString("dlna_url", null) ?: return
        val tag = prefs.getString("dlna_tag", null)
        if (System.currentTimeMillis() - prefs.getLong("dlna_at", 0) > 8 * 3_600_000L) { clearDlna(); return }
        scope.launch {
            val dev = runCatching { Dlna.describe(http, loc) }.getOrNull() ?: return@launch
            val t = DlnaTarget(dev, http, scope) { player.remoteChanged() }
            val (state, uri) = runCatching { t.probe() }.getOrNull() ?: return@launch
            if (uri != url || state !in setOf("PLAYING", "PAUSED_PLAYBACK", "TRANSITIONING")) { clearDlna(); return@launch }
            if (current != null) return@launch
            t.tag = tag
            t.resumeWatching(state)
            adopt(t, CastDevice("dlna:" + dev.location, dev.name, CastKind.Dlna, dev.model.ifBlank { "Smart TV" }), tag)
        }
    }

    private fun saveDlna(t: DlnaTarget, media: RemoteMedia) {
        // Links served by this phone stop working once the app closes: nothing to pick up later.
        if (server.owns(media.url)) { clearDlna(); return }
        prefs.edit().putString("dlna_location", t.device.location).putString("dlna_url", media.url)
            .putString("dlna_tag", media.tag).putLong("dlna_at", System.currentTimeMillis()).apply()
    }

    private fun clearDlna() = prefs.edit().clear().apply()

    // ---- Scanning ---------------------------------------------------------------------------

    fun startScan() {
        _scanning.value = true
        if (castContext != null) runCatching { router?.addCallback(selector, routerCallback, MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY or MediaRouter.CALLBACK_FLAG_PERFORM_ACTIVE_SCAN) }
        publish()
        dlnaJob?.cancel()
        dlnaJob = scope.launch {
            runCatching {
                Dlna.discover(context, http, 9_000) { d ->
                    dlna[d.location] = d
                    scope.launch(Dispatchers.Main) { publish() }
                }
            }
            delay(300)
            _scanning.value = false
        }
    }

    fun stopScan() {
        dlnaJob?.cancel()
        _scanning.value = false
        runCatching { router?.removeCallback(routerCallback) }
    }

    // ---- Connection -------------------------------------------------------------------------

    fun connect(dev: CastDevice) {
        if (player.ui.value.mode == PlayMode.Youtube) {
            toast("Vídeos do YouTube não podem ser transmitidos por aqui. Use \"Abrir em outro app\".", true)
            return
        }
        if (_conn.value.device?.id == dev.id) return
        current?.let { detach(resume = false) }
        _conn.value = CastConn(dev, connecting = true)
        when (dev.kind) {
            CastKind.Chromecast -> {
                val route = router?.routes?.firstOrNull { "cast:" + it.id == dev.id }
                if (route == null || castContext == null) {
                    _conn.value = CastConn()
                    toast("Chromecast indisponível. Verifique o Wi-Fi.", true)
                    return
                }
                pendingCast = dev
                runCatching { router?.selectRoute(route) }.onFailure {
                    _conn.value = CastConn(); toast("Não foi possível conectar ao Chromecast.", true)
                }
            }
            CastKind.Dlna -> {
                val d = dlna[dev.id.removePrefix("dlna:")] ?: run { _conn.value = CastConn(); return }
                attach(DlnaTarget(d, http, scope) { player.remoteChanged() }, dev)
            }
        }
    }

    private fun attach(t: RemoteTarget, dev: CastDevice) {
        current = t
        _conn.value = CastConn(dev, connecting = true)
        player.beginRemote(t)
        // Chromecast sessions already get the Cast notification; DLNA needs ours to stay alive.
        if (t.kind == CastKind.Dlna) CastService.start(context)
        push()
    }

    /** Sends the current video to the device (also called after a new video resolves while casting). */
    fun push() {
        val t = current ?: return
        pushJob?.cancel()
        pushJob = scope.launch(Dispatchers.Main) {
            val u = player.ui.value
            if (u.mode == PlayMode.Youtube) {
                toast("Vídeos do YouTube não podem ser transmitidos.", true)
                disconnect()
                return@launch
            }
            val r = player.lastMedia ?: return@launch
            _conn.update { it.copy(connecting = true) }
            try {
                val media = build(r, forCast = t.kind == CastKind.Chromecast)
                if (t.kind == CastKind.Chromecast && server.owns(media.url)) CastService.start(context)
                val (pos, playing) = player.remoteStartPoint()
                t.load(media, pos, playing)
                if (current !== t) return@launch
                if (t is DlnaTarget) { t.tag = media.tag; saveDlna(t, media) }
                _conn.update { it.copy(connecting = false) }
                player.remoteLoaded()
            } catch (e: Exception) {
                if (e is kotlinx.coroutines.CancellationException) throw e
                if (current !== t) return@launch
                toast(e.message ?: "A TV não conseguiu abrir este vídeo.", true)
                disconnect()
            }
        }
    }

    fun disconnect(resume: Boolean = true) = detach(resume)

    private fun detach(resume: Boolean) {
        val t = current
        current = null
        pushJob?.cancel()
        _conn.value = CastConn()
        if (t == null) return
        clearDlna()
        t.stop()
        if (t.kind == CastKind.Chromecast) runCatching { castContext?.sessionManager?.endCurrentSession(true) }
        player.endRemote(resume)
        CastService.stop(context)
    }

    val isCasting get() = current != null

    @androidx.annotation.VisibleForTesting
    internal fun debugState(devices: List<CastDevice>, conn: CastConn, scanning: Boolean) {
        _devices.value = devices; _conn.value = conn; _scanning.value = scanning
    }

    // ---- Media URLs ------------------------------------------------------------------------------

    private suspend fun build(r: PlayerController.Resolved, forCast: Boolean): RemoteMedia = withContext(Dispatchers.IO) {
        val u = player.ui.value
        val sel = u.selection ?: throw IllegalStateException("Nada tocando.")
        val meta = u.meta ?: sel.media
        val lang = settings().subtitleLang
        val subs = r.subtitles
            .sortedByDescending { lang.isNotBlank() && it.lang.startsWith(lang.take(2), ignoreCase = true) }
            .take(8)
            .map { s ->
                RemoteSub(
                    url = server.publish(StreamServer.Entry.Sub(s.url, vtt = true), "sub.vtt"),
                    srtUrl = server.publish(StreamServer.Entry.Sub(s.url, vtt = false), "sub.srt"),
                    lang = s.lang, label = s.label.ifBlank { s.lang },
                )
            }
            .let { if (lang.isBlank()) emptyList() else it }
        RemoteMedia(
            url = mediaUrl(r, sel.media.name, forCast),
            mime = mimeFor(r, if (forCast) Target.Cast else Target.Dlna),
            title = sel.media.name,
            subtitle = listOfNotNull(episodeLabel(sel.videoId), meta.releaseInfo.ifBlank { null }).joinToString(" · ").ifBlank { null },
            poster = meta.poster.ifBlank { meta.art }.ifBlank { null },
            subs = subs,
            live = sel.media.type == "tv",
            tag = org.json.JSONObject().put("k", sel.key).put("v", sel.videoId).put("m", sel.media.key).toString(),
        )
    }

    private fun mediaUrl(r: PlayerController.Resolved, name: String, forCast: Boolean): String {
        val uri = r.uri
        val file = uri.lastPathSegment?.takeIf { it.contains('.') } ?: name
        return when (uri.scheme) {
            "torrent" -> server.publish(StreamServer.Entry.Torrent(uri, r.mime), file)
            "content", "file" -> server.publish(StreamServer.Entry.Local(uri, r.mime), file)
            else -> {
                val host = uri.host ?: ""
                val loopback = host == "127.0.0.1" || host == "localhost" || host == "::1" || host == "0.0.0.0"
                val adaptive = r.mime == MimeTypes.APPLICATION_M3U8 || r.mime == MimeTypes.APPLICATION_MPD
                if (r.headers.isNotEmpty() || loopback || (forCast && adaptive)) {
                    server.publish(StreamServer.Entry.Web(uri.toString(), r.headers, r.mime), file)
                } else uri.toString()
            }
        }
    }

    private enum class Target { Cast, Dlna, App }

    private fun mimeFor(r: PlayerController.Resolved, target: Target): String {
        val m = r.mime
        return when {
            m == MimeTypes.APPLICATION_M3U8 -> if (target == Target.Dlna) "application/vnd.apple.mpegurl" else "application/x-mpegURL"
            m == MimeTypes.APPLICATION_MPD -> "application/dash+xml"
            m == MimeTypes.VIDEO_MATROSKA -> if (target == Target.Cast) "video/mp4" else "video/x-matroska"
            m == MimeTypes.VIDEO_WEBM -> "video/webm"
            m == null -> if (target == Target.App) "video/*" else "video/mp4"
            else -> m
        }
    }

    // ---- Other apps (Web Video Caster, VLC, MX Player…) ---------------------------------------

    /** Intent that opens the current video in another app. The link keeps working while WatchX is running. */
    suspend fun handoffIntent(): Intent = withContext(Dispatchers.Main) {
        val u = player.ui.value
        val sel = u.selection ?: throw IllegalStateException("Nada tocando.")
        val pos = player.positionNow()
        if (u.mode == PlayMode.Youtube) {
            val id = sel.stream.ytId ?: sel.media.id
            return@withContext Intent.createChooser(
                Intent(Intent.ACTION_VIEW, Uri.parse("https://www.youtube.com/watch?v=$id&t=${pos / 1000}s")),
                "Abrir com",
            )
        }
        val r = player.lastMedia ?: throw IllegalStateException("Espere o vídeo começar a carregar.")
        val url = withContext(Dispatchers.IO) { mediaUrl(r, sel.media.name, forCast = false) }
        val mime = mimeFor(r, Target.App)
        val sub = r.subtitles.firstOrNull()?.let { s -> server.publish(StreamServer.Entry.Sub(s.url, vtt = false), "sub.srt") }
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(Uri.parse(url), mime)
            putExtra("title", sel.media.name + (episodeLabel(sel.videoId)?.let { " · $it" } ?: ""))
            putExtra("position", pos.toInt())
            putExtra("return_result", false)
            if (sub != null) {
                putExtra("subtitles_location", sub)
                putExtra("subs", arrayOf<Parcelable>(Uri.parse(sub)))
                putExtra("subs.name", arrayOf("Legenda"))
            }
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (server.owns(url)) CastService.start(context, handoff = true)
        Intent.createChooser(intent, "Abrir com (Web Video Caster, VLC…)").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
}
