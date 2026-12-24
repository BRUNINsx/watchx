package com.watchx.app.player

import android.content.Context
import android.net.Uri
import android.os.Looper
import android.os.SystemClock
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.VideoSize
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.TransferListener
import androidx.media3.datasource.okhttp.OkHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.core.Settings
import com.watchx.app.core.SubtitleInfo
import com.watchx.app.core.UserError
import com.watchx.app.core.await
import com.watchx.app.cast.RemoteTarget
import com.watchx.app.torrent.TorrentEngine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import kotlin.math.abs

enum class PlayMode { None, Exo, Youtube }

data class TrackOption(
    val key: String, val label: String, val detail: String, val selected: Boolean, val type: Int, val groupIndex: Int, val trackIndex: Int,
    val lang: String? = null,
    /** Format id: "addon:<subtitle id>" for subtitles that came from an addon. */
    val fid: String? = null,
)

data class PlayerUi(
    val selection: Selection? = null,
    val meta: Meta? = null,
    val mode: PlayMode = PlayMode.None,
    val loading: Boolean = false,
    val phase: String = "Preparando seu vídeo…",
    val error: String? = null,
    val playing: Boolean = false,
    val buffering: Boolean = false,
    val ended: Boolean = false,
    val duration: Long = 0,
    val speed: Float = 1f,
    val audio: List<TrackOption> = emptyList(),
    val subs: List<TrackOption> = emptyList(),
    val video: List<TrackOption> = emptyList(),
    val subsOff: Boolean = true,
    val aspect: Float = 16f / 9f,
    val following: Boolean = false,
    val isTorrent: Boolean = false,
    val resumedFrom: Long = 0,
    val generation: Int = 0,
    /** Name of the TV/Chromecast playing this video, if any. */
    val casting: String? = null,
    val castReady: Boolean = false,
    /** Every subtitle the addons offer for this video (only the chosen ones are loaded into the player). */
    val addonSubs: List<SubtitleInfo> = emptyList(),
    val subsSearching: Boolean = false,
    val subsSearched: Boolean = false,
    /** Subtitle being loaded after the user picked it. */
    val subLoading: String? = null,
    /** Known openings/endings of this episode (AniSkip). */
    val skips: List<com.watchx.app.core.SkipSegment> = emptyList(),
    /** What the "Pular…" button does right now, if it shows. */
    val skipOffer: SkipOffer? = null,
)

/**
 * The skip button. kind: "op"/"ed"/"recap" (known times), "learned" (where this series' opening was skipped
 * before) or "guess" (no data: jumps the usual opening length, shown only with the controls).
 */
data class SkipOffer(val label: String, val target: Long, val kind: String, val key: String, val next: Boolean = false) {
    val subtle get() = kind == "guess"
}

/** Bridge used when the YouTube iframe player is the active surface. */
interface YoutubeBridge {
    fun play()
    fun pause()
    fun seek(ms: Long)
    fun position(): Long
    fun duration(): Long
    fun isPlaying(): Boolean
}

/** Owns the ExoPlayer, resolves addon streams into media and keeps watch-party sync. */
class PlayerController(
    private val context: Context,
    private val http: OkHttpClient,
    private val torrent: () -> TorrentEngine,
    private val scope: CoroutineScope,
) {
    private val _ui = MutableStateFlow(PlayerUi())
    val ui: StateFlow<PlayerUi> = _ui.asStateFlow()

    var exo: ExoPlayer? = null; private set
    var youtube: YoutubeBridge? = null
    private var loadJob: Job? = null
    private var ticker: Job? = null
    private var generation = 0
    private var startAt = 0L
    private var wantPlaying = true
    private var suppressUntil = 0L
    private var ready = false
    private var target: Triple<Long, Boolean, Long>? = null
    private var settings = Settings()
    private var torrentUsed = false
    /** Addon subtitles currently loaded into the media item. */
    private var attachedSubs = listOf<SubtitleInfo>()
    /** Format id of the subtitle to select once the reloaded media reports its tracks. */
    private var pendingSub: String? = null

    /** Called when the host changes playback (play/pause/seek). */
    var onUserChange: () -> Unit = {}
    var onProgress: (Selection, Long, Long) -> Unit = { _, _, _ -> }
    var onEnded: () -> Unit = {}
    /** A new video was resolved (the cast manager re-sends it to the TV). */
    var onMediaResolved: () -> Unit = {}
    var onStopped: () -> Unit = {}
    /** Short message for the user (toast). */
    var onNotice: (String) -> Unit = {}
    /** Opening learned for this series, if any. */
    var introMark: (Selection) -> com.watchx.app.core.IntroMark? = { null }
    var onIntroLearned: (Selection, com.watchx.app.core.IntroMark) -> Unit = { _, _ -> }
    /** Asked once per episode when its length is known, to look up opening times. */
    var onNeedSkips: (Selection, Long) -> Unit = { _, _ -> }
    var hasNextEpisode: () -> Boolean = { false }
    var onSkipToNext: () -> Unit = {}
    private var skipsAsked = false
    /** A skip was used in this episode: stop offering the guessed one. */
    private var skipTaken = false
    private val autoSkipped = HashSet<String>()
    /** Last skip by guess: start, where it landed, when. A seek soon after fine-tunes the learned length. */
    private var learning: Triple<Long, Long, Long>? = null

    /** Resolved media of the current video (URL, headers, subtitles). */
    var lastMedia: Resolved? = null; private set
    /** Active TV/Chromecast. While set, every control is routed to it and the local player stays paused. */
    var remote: RemoteTarget? = null; private set
    private var remoteStart = 0L to true
    private var remoteReady = false
    private var remoteEnded = false
    /** The TV was already playing when the app opened: nothing is loaded on the phone. */
    private var adopted = false
    val isAdopted get() = adopted && remote != null

    private val listener = object : Player.Listener {
        override fun onPlaybackStateChanged(state: Int) {
            val p = exo ?: return
            if (state == Player.STATE_READY && !ready) {
                ready = true
                if (startAt > 150) p.seekTo(startAt)
                if (remote != null) p.playWhenReady = false
                else target?.let { applySync(it.first + if (it.second) SystemClock.elapsedRealtime() - it.third else 0, it.second) }
                    ?: run { p.playWhenReady = wantPlaying }
            }
            val casting = remote != null
            _ui.update {
                it.copy(
                    loading = state == Player.STATE_IDLE && it.error == null && it.loading,
                    buffering = if (casting) it.buffering else state == Player.STATE_BUFFERING,
                    ended = if (casting) it.ended else state == Player.STATE_ENDED,
                    duration = p.duration.takeIf { d -> d > 0 } ?: it.duration,
                )
            }
            if (state == Player.STATE_READY) _ui.update { it.copy(loading = false) }
            if (state == Player.STATE_ENDED && !casting) { saveProgress(); onEnded() }
        }

        override fun onIsPlayingChanged(isPlaying: Boolean) {
            if (remote != null) return
            positionNow()
            _ui.update { it.copy(playing = isPlaying) }
            if (!isPlaying) saveProgress()
        }

        override fun onPlayWhenReadyChanged(playWhenReady: Boolean, reason: Int) {
            if (remote != null) return
            positionNow()
            if (reason == Player.PLAY_WHEN_READY_CHANGE_REASON_USER_REQUEST && SystemClock.elapsedRealtime() > suppressUntil) onUserChange()
        }

        override fun onPositionDiscontinuity(old: Player.PositionInfo, new: Player.PositionInfo, reason: Int) {
            if (remote != null) return
            positionNow()
            if (reason == Player.DISCONTINUITY_REASON_SEEK && SystemClock.elapsedRealtime() > suppressUntil) onUserChange()
        }

        override fun onPlayerError(error: PlaybackException) {
            if (remote != null) return // the TV may well play what this phone cannot decode
            val bad = pendingSub
            val media = lastMedia
            if (bad != null && media != null) {
                // The subtitle just picked broke loading: drop it and carry on without it.
                val p = exo ?: return
                pendingSub = null
                attachedSubs = attachedSubs.filter { "addon:" + it.id != bad }
                p.setMediaSource(mediaSource(media, attachedSubs), p.currentPosition)
                p.prepare()
                _ui.update { it.copy(subLoading = null) }
                onNotice("Essa legenda não abriu. Escolha outra.")
                return
            }
            _ui.update { it.copy(error = describe(error), loading = false, buffering = false) }
        }

        override fun onTracksChanged(tracks: Tracks) = refreshTracks(tracks)

        override fun onVideoSizeChanged(videoSize: VideoSize) {
            if (videoSize.width > 0 && videoSize.height > 0) {
                val a = videoSize.width * videoSize.pixelWidthHeightRatio / videoSize.height
                _ui.update { it.copy(aspect = a) }
            }
        }

        override fun onPlaybackParametersChanged(p: PlaybackParameters) { _ui.update { it.copy(speed = p.speed) } }
    }

    private fun ensurePlayer(): ExoPlayer {
        exo?.let { return it }
        val renderers = DefaultRenderersFactory(context)
            .setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON)
            .setEnableDecoderFallback(true)
        val selector = DefaultTrackSelector(context)
        val load = DefaultLoadControl.Builder()
            .setBufferDurationsMs(20_000, 90_000, 1_200, 2_500)
            .setBackBuffer(30_000, true)
            .build()
        val p = ExoPlayer.Builder(context, renderers)
            .setTrackSelector(selector)
            .setLoadControl(load)
            .setSeekBackIncrementMs(10_000)
            .setSeekForwardIncrementMs(10_000)
            .build()
        p.addListener(listener)
        p.setHandleAudioBecomingNoisy(true)
        exo = p
        return p
    }

    @Volatile private var snapPos = 0L
    @Volatile private var snapAt = 0L
    @Volatile private var snapPlaying = false
    @Volatile private var snapSpeed = 1f
    private fun onMain() = Looper.myLooper() == Looper.getMainLooper()

    /** Current position. Safe from any thread: off the main thread it extrapolates the last snapshot. */
    fun positionNow(): Long {
        remote?.let { return it.position() }
        if (!onMain()) {
            val p = snapPos
            return if (snapPlaying) p + ((SystemClock.elapsedRealtime() - snapAt) * snapSpeed).toLong() else p
        }
        val pos = when (_ui.value.mode) {
            PlayMode.Youtube -> youtube?.position() ?: 0
            PlayMode.Exo -> exo?.currentPosition ?: 0
            PlayMode.None -> 0
        }
        snapPos = pos
        snapAt = SystemClock.elapsedRealtime()
        snapPlaying = isPlayingMain()
        snapSpeed = if (_ui.value.mode == PlayMode.Exo) exo?.playbackParameters?.speed ?: 1f else 1f
        return pos
    }

    fun bufferedNow(): Long = if (remote != null) 0 else if (onMain()) exo?.bufferedPosition ?: 0 else 0
    fun durationNow(): Long = remote?.duration()?.takeIf { it > 0 } ?: when (_ui.value.mode) {
        PlayMode.Youtube -> youtube?.duration() ?: 0
        else -> exo?.duration?.takeIf { it > 0 } ?: _ui.value.duration
    }
    fun isPlayingNow(): Boolean = remote?.isPlaying() ?: if (onMain()) isPlayingMain().also { snapPlaying = it } else snapPlaying

    private fun isPlayingMain(): Boolean = when (_ui.value.mode) {
        PlayMode.Youtube -> youtube?.isPlaying() ?: false
        else -> exo?.let { it.playWhenReady && it.playbackState != Player.STATE_ENDED } ?: false
    }

    /** Load a selection. [following] = watch-party guest (host controls playback). */
    fun load(sel: Selection, startMs: Long, play: Boolean, settings: Settings, meta: Meta? = null, following: Boolean = false, inRoom: Boolean = false) {
        this.settings = settings
        adopted = false
        skipsAsked = false
        skipTaken = false
        learning = null
        loadJob?.cancel()
        generation++
        val gen = generation
        startAt = startMs
        wantPlaying = play
        ready = false
        target = if (following) Triple(startMs, play, SystemClock.elapsedRealtime()) else null
        val yt = sel.stream.ytId ?: if (sel.media.isYoutube) sel.media.id else null
        lastMedia = null
        remoteStart = startMs to play
        remoteReady = false
        remoteEnded = false
        _ui.value = PlayerUi(
            casting = remote?.name,
            selection = sel, meta = meta ?: _ui.value.meta?.takeIf { it.id == sel.media.id && it.type == sel.media.type },
            mode = if (yt != null) PlayMode.Youtube else PlayMode.Exo, loading = true,
            following = following, isTorrent = sel.stream.isTorrent, resumedFrom = if (startMs > 5_000 && !following) startMs else 0,
            generation = gen,
            addonSubs = sel.stream.subtitles.distinctBy { it.url },
        )
        attachedSubs = emptyList()
        pendingSub = null
        if (yt != null) {
            exo?.stop()
            if (remote != null) onMediaResolved()
            startTicker()
            return
        }
        val p = ensurePlayer()
        p.stop()
        p.setAudioAttributes(
            AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MOVIE).build(),
            !inRoom,
        )
        p.setPlaybackSpeed(1f)
        (p.trackSelector as? DefaultTrackSelector)?.let { ts ->
            ts.setParameters(
                ts.buildUponParameters()
                    .setPreferredAudioLanguages("pt", "por", "en")
                    .setPreferredTextLanguage(settings.subtitleLang.takeIf { it.isNotBlank() })
                    .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, settings.subtitleLang.isBlank())
                    .clearOverrides()
            )
        }
        loadJob = scope.launch {
            try {
                val media = resolve(sel, settings) { phase -> if (gen == generation) _ui.update { it.copy(phase = phase) } }
                if (gen != generation) return@launch
                lastMedia = media
                if (remote != null) onMediaResolved()
                attachedSubs = initialSubs(media.subtitles, settings.subtitleLang)
                p.setMediaSource(mediaSource(media, attachedSubs), if (startMs > 150 && !following) startMs else 0)
                p.prepare()
                p.playWhenReady = if (following || remote != null) false else play
                _ui.update { it.copy(phase = "Carregando…") }
                startTicker()
            } catch (e: Exception) {
                if (gen == generation) _ui.update { it.copy(error = e.message ?: "Não foi possível abrir esta fonte.", loading = false) }
            }
        }
    }

    data class Resolved(val uri: Uri, val headers: Map<String, String>, val mime: String?, val subtitles: List<SubtitleInfo>)

    private suspend fun resolve(sel: Selection, s: Settings, phase: (String) -> Unit): Resolved {
        val st = sel.stream
        val subs = st.subtitles
        st.infoHash?.let { hash ->
            if (!Regex("^[a-f0-9]{40}$").matches(hash)) throw UserError("Hash do torrent inválido.")
            val server = s.streamingServer.trim().trimEnd('/')
            if (s.torrentEngine || server.isEmpty()) {
                phase("Conectando ao torrent…")
                torrentUsed = true
                val tf = torrent().open(hash, st.fileIdx, st.trackers, st.filename)
                phase("Baixando o início do vídeo…")
                return Resolved(torrent().uri(tf), emptyMap(), mimeFor(tf.name), subs)
            }
            return Resolved(Uri.parse("$server/$hash/${st.fileIdx ?: "null"}"), emptyMap(), null, subs)
        }
        val url = st.url ?: throw UserError(
            if (st.externalUrl != null) "Este complemento só oferece reprodução externa. Escolha uma fonte direta."
            else "Esta fonte não oferece vídeo compatível."
        )
        val headers = st.requestHeaders
        var mime = mimeFor(Uri.parse(url).path ?: "")
        if (mime == null && (url.startsWith("http"))) {
            mime = withTimeoutOrNull(5_000) {
                runCatching {
                    val req = Request.Builder().url(url).head().apply { headers.forEach { (k, v) -> header(k, v) } }.build()
                    http.newCall(req).await().use { r -> r.header("Content-Type") }
                }.getOrNull()
            }?.let { ct ->
                when {
                    ct.contains("mpegurl", true) -> MimeTypes.APPLICATION_M3U8
                    ct.contains("dash+xml", true) -> MimeTypes.APPLICATION_MPD
                    else -> null
                }
            }
        }
        return Resolved(Uri.parse(url), headers, mime, subs)
    }

    private fun mimeFor(path: String): String? {
        val p = path.lowercase()
        return when {
            p.endsWith(".m3u8") || p.contains(".m3u8?") -> MimeTypes.APPLICATION_M3U8
            p.endsWith(".mpd") -> MimeTypes.APPLICATION_MPD
            p.endsWith(".mkv") -> MimeTypes.VIDEO_MATROSKA
            p.endsWith(".mp4") || p.endsWith(".m4v") -> MimeTypes.VIDEO_MP4
            p.endsWith(".webm") -> MimeTypes.VIDEO_WEBM
            else -> null
        }
    }

    /**
     * Only subtitles in the preferred language are loaded up front (ExoPlayer downloads every sidecar file when it
     * prepares); the rest are listed in the player and loaded when picked.
     */
    private fun initialSubs(all: List<SubtitleInfo>, pref: String): List<SubtitleInfo> {
        if (pref.isBlank()) return emptyList()
        val fam = SubtitleInfo.langFamily(pref)
        val mine = all.filter { it.family == fam }
        // Brazilian Portuguese first for "por".
        return (if (fam == "pt") mine.sortedBy { if (it.lang.lowercase() in setOf("pob", "pt-br", "ptbr", "pb")) 0 else 1 } else mine).take(3)
    }

    private fun mediaSource(media: Resolved, subs: List<SubtitleInfo>) =
        DefaultMediaSourceFactory(dataSources(media.headers, media.uri.scheme == "torrent")).createMediaSource(
            MediaItem.Builder()
                .setUri(media.uri)
                .apply { media.mime?.let { setMimeType(it) } }
                .setSubtitleConfigurations(subs.mapNotNull { s -> subtitleConfig(s) })
                .build()
        )

    /** Turns on an addon subtitle; loads it into the player first if needed (keeps position and play state). */
    fun useSubtitle(s: SubtitleInfo) {
        val p = exo ?: return
        val fid = "addon:" + s.id
        textOption(p.currentTracks, fid)?.let { selectTrack(it); return }
        val media = lastMedia ?: return
        attachedSubs = (attachedSubs.filter { it.id != s.id } + s).takeLast(6)
        pendingSub = fid
        val pos = p.currentPosition
        val play = p.playWhenReady
        suppressUntil = SystemClock.elapsedRealtime() + 2500
        p.setMediaSource(mediaSource(media, attachedSubs), pos)
        p.prepare()
        p.playWhenReady = play
        _ui.update { it.copy(subLoading = s.id) }
        val gen = generation
        scope.launch {
            delay(20_000)
            if (gen == generation && pendingSub == fid) {
                pendingSub = null
                _ui.update { it.copy(subLoading = null) }
                onNotice("A legenda demorou para carregar. Tente outra.")
            }
        }
    }

    fun addSubtitleOptions(list: List<SubtitleInfo>) = _ui.update {
        it.copy(addonSubs = (it.addonSubs + list).distinctBy { s -> s.url }, subsSearching = false, subsSearched = true)
    }

    fun setSubsSearching() = _ui.update { it.copy(subsSearching = true) }

    private fun textOption(tracks: Tracks, fid: String): TrackOption? {
        tracks.groups.forEachIndexed { gi, g ->
            if (g.type != C.TRACK_TYPE_TEXT) return@forEachIndexed
            for (ti in 0 until g.length) {
                val f = g.getTrackFormat(ti)
                if (f.id?.contains(fid) == true) return TrackOption("t$gi:$ti", "", "", g.isTrackSelected(ti), g.type, gi, ti, f.language, f.id)
            }
        }
        return null
    }

    private fun exoLang(code: String): String = when (code.lowercase()) {
        "pob", "pt-br", "ptbr", "pb" -> "pt-BR"
        else -> SubtitleInfo.langFamily(code).ifEmpty { "und" }
    }

    private fun subtitleConfig(s: SubtitleInfo): MediaItem.SubtitleConfiguration? {
        val path = Uri.parse(s.url).path?.lowercase() ?: ""
        val mime = when {
            path.endsWith(".vtt") -> MimeTypes.TEXT_VTT
            path.endsWith(".ass") || path.endsWith(".ssa") -> MimeTypes.TEXT_SSA
            path.endsWith(".ttml") || path.endsWith(".dfxp") -> MimeTypes.APPLICATION_TTML
            else -> MimeTypes.APPLICATION_SUBRIP
        }
        return MediaItem.SubtitleConfiguration.Builder(Uri.parse(s.url))
            .setMimeType(mime)
            .setLanguage(exoLang(s.lang))
            .setLabel(s.label + " · complemento")
            .setId("addon:" + s.id)
            .build()
    }

    private fun dataSources(headers: Map<String, String>, withTorrent: Boolean): DataSource.Factory {
        val httpFactory = OkHttpDataSource.Factory(http).setDefaultRequestProperties(headers)
        val base = DefaultDataSource.Factory(context, httpFactory)
        if (!withTorrent) return base
        val torrentFactory = torrent().dataSourceFactory()
        return DataSource.Factory { SchemeSwitchingDataSource(base.createDataSource(), torrentFactory.createDataSource()) }
    }

    private fun startTicker() {
        ticker?.cancel()
        ticker = scope.launch {
            var n = 0
            while (isActive) {
                delay(500)
                val here = positionNow()
                if (remote != null) remoteChanged()
                updateSkip(here, durationNow())
                n++
                if (n % 2 == 1) continue
                val sel = _ui.value.selection ?: continue
                if (_ui.value.isTorrent && n % 2 == 0) runCatching { torrent().refreshStats() }
                if (n % 5 == 0 && isPlayingNow()) {
                    val d = durationNow()
                    onProgress(sel, positionNow(), if (d > 0) d else 0)
                }
                if (_ui.value.mode == PlayMode.Exo) exo?.duration?.takeIf { it > 0 && it != _ui.value.duration }?.let { d -> _ui.update { it.copy(duration = d) } }
            }
        }
    }

    fun saveProgress() {
        val sel = _ui.value.selection ?: return
        val pos = positionNow()
        if (pos > 1000) onProgress(sel, pos, durationNow().coerceAtLeast(0))
    }

    fun ytReady() {
        ready = true
        val yt = youtube ?: return
        target?.let { applySync(it.first + if (it.second) SystemClock.elapsedRealtime() - it.third else 0, it.second); return }
        if (startAt > 150) yt.seek(startAt)
        if (wantPlaying) yt.play()
        _ui.update { it.copy(loading = false) }
    }

    fun ytState(playing: Boolean, buffering: Boolean, ended: Boolean) {
        _ui.update { it.copy(playing = playing, buffering = buffering, ended = ended, loading = false) }
        if (ended) { saveProgress(); onEnded() }
    }

    fun ytError(msg: String) = _ui.update { it.copy(error = msg, loading = false) }

    // ---- Controls -------------------------------------------------------------------------

    fun play() { remote?.let { if (remoteEnded) it.seek(0); it.play(); remoteEnded = false; remoteChanged(); onUserChange(); return }; suppressUntil = 0; if (_ui.value.mode == PlayMode.Youtube) youtube?.play() else exo?.let { if (it.playbackState == Player.STATE_ENDED) it.seekTo(0); it.play() }; if (_ui.value.mode == PlayMode.Youtube) onUserChange() }
    fun pause() { remote?.let { it.pause(); remoteChanged(); onUserChange(); return }; if (_ui.value.mode == PlayMode.Youtube) { youtube?.pause(); onUserChange() } else exo?.pause() }
    fun toggle() = if (isPlayingNow()) pause() else play()
    fun seekTo(ms: Long) {
        val d = durationNow()
        val t = if (d > 0) ms.coerceIn(0, d) else ms.coerceAtLeast(0)
        learning?.let { (start, landed, at) ->
            // Adjusting right after a guessed skip: remember the real end of the opening.
            val sel = _ui.value.selection
            if (sel != null && SystemClock.elapsedRealtime() - at < 25_000 && kotlin.math.abs(t - landed) < 90_000 && t - start > 15_000) {
                learning = Triple(start, t, at)
                onIntroLearned(sel, com.watchx.app.core.IntroMark(start, t - start))
            } else if (SystemClock.elapsedRealtime() - at >= 25_000) learning = null
        }
        remote?.let { it.seek(t); remoteChanged(); onUserChange(); return }
        if (_ui.value.mode == PlayMode.Youtube) { youtube?.seek(t); onUserChange() } else exo?.seekTo(t)
    }
    fun seekBy(delta: Long) = seekTo(positionNow() + delta)
    fun setSpeed(s: Float) { if (remote != null) return; exo?.setPlaybackSpeed(s); _ui.update { it.copy(speed = s) } }

    // ---- Skip opening / ending ----------------------------------------------------------------

    fun setSkips(sel: Selection, skips: List<com.watchx.app.core.SkipSegment>) {
        _ui.update { if (it.selection?.key == sel.key) it.copy(skips = skips) else it }
    }

    private fun isEpisode(sel: Selection) = !sel.media.isYoutube && sel.media.directUrl.isEmpty() && sel.videoId != sel.media.id

    private fun updateSkip(pos: Long, dur: Long) {
        val u = _ui.value
        val sel = u.selection
        val mode = settings.skipIntro
        val live = ready || (remote != null && remoteReady)
        if (sel == null || mode == "off" || u.following || u.mode != PlayMode.Exo || !isEpisode(sel) || !live || u.error != null) {
            setOffer(null); return
        }
        if (!skipsAsked && dur > 60_000) { skipsAsked = true; onNeedSkips(sel, dur) }
        var offer: SkipOffer? = null
        val seg = u.skips.firstOrNull { pos >= it.start - 1000 && pos < it.end - 1500 }
        if (seg != null) {
            val key = "${sel.key}|${seg.type}|${seg.start}"
            offer = when (seg.type) {
                "ed" -> if (dur > 0 && seg.end >= dur - 20_000 && hasNextEpisode()) SkipOffer("Próximo episódio", seg.end, "ed", key, next = true)
                    else SkipOffer("Pular encerramento", seg.end, "ed", key)
                "recap" -> SkipOffer("Pular resumo", seg.end, "recap", key)
                else -> SkipOffer("Pular abertura", seg.end, "op", key)
            }
            if (mode == "auto" && seg.type != "ed" && autoSkipped.add(key)) {
                seekTo(seg.end)
                onNotice(if (seg.type == "recap") "Resumo pulado." else "Abertura pulada.")
                offer = null
            }
        } else if (u.skips.none { it.type == "op" } && (dur == 0L || dur > 8 * 60_000)) {
            val mark = introMark(sel)
            if (mark != null) {
                val end = mark.start + mark.length
                if (pos >= (mark.start - 30_000).coerceAtLeast(0) && pos < end - 3_000 && pos < 15 * 60_000) {
                    offer = SkipOffer("Pular abertura", end, "learned", "${sel.key}|learned")
                }
            }
            if (offer == null && !skipTaken && pos in 3_000 until 10 * 60_000) offer = SkipOffer("Pular abertura", 0, "guess", "${sel.key}|guess")
        }
        setOffer(offer)
    }

    private fun setOffer(o: SkipOffer?) {
        val cur = _ui.value.skipOffer
        if (cur?.key != o?.key || cur?.label != o?.label) _ui.update { it.copy(skipOffer = o) }
    }

    /** Inside the known ending (AniSkip) of this episode: counts as watched. */
    fun inCredits(pos: Long, dur: Long): Boolean =
        _ui.value.skips.any { it.type == "ed" && pos >= it.start && (dur <= 0 || it.end >= dur - 90_000) }

    /** The "Pular…" button. */
    fun takeSkip() {
        val u = _ui.value
        val o = u.skipOffer ?: return
        val sel = u.selection ?: return
        if (o.next) { setOffer(null); onSkipToNext(); return }
        val pos = positionNow()
        val mark = introMark(sel)
        val target = if (o.kind == "guess") pos + (mark?.length ?: settings.introSeconds * 1000L) else o.target
        learning = null
        skipTaken = true
        seekTo(target)
        if (o.kind == "guess" || o.kind == "learned") {
            val start = if (o.kind == "learned") mark?.start ?: pos else pos
            learning = Triple(start, target, SystemClock.elapsedRealtime())
            onIntroLearned(sel, com.watchx.app.core.IntroMark(start, target - start))
        }
        setOffer(null)
    }

    /** The episode list arrived after the video started. */
    fun setMeta(sel: Selection, meta: Meta) {
        _ui.update { if (it.selection?.key == sel.key) it.copy(meta = meta) else it }
    }

    fun retry() {
        val u = _ui.value
        val sel = u.selection ?: return
        load(sel, positionNow().takeIf { it > 0 } ?: startAt, true, settings, u.meta, u.following)
    }

    fun stop() {
        saveProgress()
        adopted = false
        if (remote != null) onStopped()
        lastMedia = null
        loadJob?.cancel()
        ticker?.cancel()
        generation++
        exo?.stop()
        exo?.clearMediaItems()
        youtube?.pause()
        _ui.value = PlayerUi()
        if (torrentUsed) runCatching { torrent().closeAll() }
    }

    fun release() {
        stop()
        exo?.release()
        exo = null
    }

    @androidx.annotation.VisibleForTesting
    internal fun debugUi(f: (PlayerUi) -> PlayerUi) = _ui.update(f)

    fun setFollowing(f: Boolean) = _ui.update { it.copy(following = f) }

    /** Guest: follow the host timeline (port of the web `sync`), with gentle speed nudges. */
    fun syncTo(pos: Long, playing: Boolean) {
        target = Triple(pos, playing, SystemClock.elapsedRealtime())
        if (!ready && remote == null) return
        applySync(pos, playing)
    }

    private fun applySync(pos: Long, playing: Boolean) {
        val cur = positionNow()
        val drift = cur - pos
        suppressUntil = SystemClock.elapsedRealtime() + 800
        remote?.let { r ->
            if (!remoteReady) return
            if (abs(drift) > if (playing) 3000 else 600) r.seek(pos)
            if (playing && !r.isPlaying()) r.play() else if (!playing && r.isPlaying()) r.pause()
            remoteChanged()
            return
        }
        if (_ui.value.mode == PlayMode.Youtube) {
            val yt = youtube ?: return
            if (abs(drift) > if (playing) 1200 else 300) yt.seek(pos)
            if (playing && !yt.isPlaying()) yt.play() else if (!playing && yt.isPlaying()) yt.pause()
            return
        }
        val p = exo ?: return
        if (playing) {
            when {
                abs(drift) > 2500 -> { p.seekTo(pos); p.setPlaybackSpeed(1f) }
                abs(drift) > 300 -> p.setPlaybackSpeed(if (drift > 0) 0.92f else 1.08f)
                else -> if (p.playbackParameters.speed != 1f) p.setPlaybackSpeed(1f)
            }
            if (!p.playWhenReady) p.play()
        } else {
            p.setPlaybackSpeed(1f)
            if (abs(drift) > 150) p.seekTo(pos)
            if (p.playWhenReady) p.pause()
        }
    }

    // ---- Remote playback (Chromecast / DLNA) -------------------------------------------------

    /** Switches output to [t]: the local player pauses and keeps its place for when casting ends. */
    fun beginRemote(t: RemoteTarget) {
        val pos = if (_ui.value.mode == PlayMode.None) 0 else positionNow()
        val playing = isPlayingNow() || (_ui.value.loading && wantPlaying)
        remote?.stop()
        suppressUntil = SystemClock.elapsedRealtime() + 1500
        exo?.pause()
        remote = t
        remoteStart = (if (pos > 0) pos else startAt) to (playing || _ui.value.following)
        remoteReady = false
        remoteEnded = false
        _ui.update { it.copy(casting = t.name, castReady = false) }
    }

    /**
     * Picks up a video the TV kept playing after the app closed: the screen controls the TV and nothing is
     * loaded on the phone until casting ends.
     */
    fun adoptRemote(t: RemoteTarget, sel: Selection, settings: Settings) {
        this.settings = settings
        skipsAsked = false
        skipTaken = false
        learning = null
        loadJob?.cancel()
        generation++
        exo?.stop()
        if (remote !== t) remote?.stop()
        remote = t
        adopted = true
        lastMedia = null
        ready = false
        target = null
        startAt = t.position()
        wantPlaying = t.isPlaying()
        remoteStart = startAt to wantPlaying
        remoteReady = true
        remoteEnded = false
        _ui.value = PlayerUi(
            selection = sel, mode = PlayMode.Exo, loading = false, casting = t.name, castReady = true,
            isTorrent = sel.stream.isTorrent, generation = generation, playing = t.isPlaying(),
            duration = t.duration(), addonSubs = sel.stream.subtitles.distinctBy { it.url },
        )
        startTicker()
        remoteChanged()
    }

    /** Where the TV should start: the guest follows the host, everyone else continues from here. */
    fun remoteStartPoint(): Pair<Long, Boolean> {
        target?.let { (pos, playing, at) -> return (pos + if (playing) SystemClock.elapsedRealtime() - at else 0) to playing }
        return remoteStart
    }

    fun remoteLoaded() {
        remoteReady = true
        _ui.update { it.copy(castReady = true, loading = false) }
        target?.let { applySync(it.first + if (it.second) SystemClock.elapsedRealtime() - it.third else 0, it.second) }
        remoteChanged()
    }

    /** Mirrors the TV state into the UI. */
    fun remoteChanged() {
        val r = remote ?: return
        val ended = r.isEnded()
        _ui.update {
            it.copy(
                playing = r.isPlaying(), buffering = remoteReady && r.isBuffering(), ended = ended,
                duration = r.duration().takeIf { d -> d > 0 } ?: it.duration,
            )
        }
        if (ended && !remoteEnded && remoteReady) { remoteEnded = true; saveProgress(); onEnded() }
    }

    /** Back to the phone: continue locally from where the TV was. */
    fun endRemote(resume: Boolean) {
        val r = remote ?: return
        val pos = r.position()
        val playing = r.isPlaying()
        remote = null
        remoteReady = false
        _ui.update { it.copy(casting = null, castReady = false) }
        if (adopted) {
            // Nothing was loaded here yet: open the video on the phone where the TV stopped.
            adopted = false
            val u = _ui.value
            val sel = u.selection ?: return
            load(sel, pos, resume && playing, settings, u.meta)
            return
        }
        if (_ui.value.mode == PlayMode.Exo) {
            val p = exo ?: return
            if (pos > 0) p.seekTo(pos)
            suppressUntil = SystemClock.elapsedRealtime() + 800
            val t = target
            when {
                t != null -> applySync(t.first + if (t.second) SystemClock.elapsedRealtime() - t.third else 0, t.second)
                resume && playing -> p.play()
                else -> p.pause()
            }
            _ui.update { it.copy(playing = p.isPlaying, buffering = p.playbackState == Player.STATE_BUFFERING) }
        }
    }

    // ---- Tracks ---------------------------------------------------------------------------

    private fun refreshTracks(tracks: Tracks) {
        val audio = mutableListOf<TrackOption>()
        val subs = mutableListOf<TrackOption>()
        val video = mutableListOf<TrackOption>()
        tracks.groups.forEachIndexed { gi, g ->
            for (ti in 0 until g.length) {
                if (!g.isTrackSupported(ti, true)) continue
                val f = g.getTrackFormat(ti)
                val sel = g.isTrackSelected(ti)
                when (g.type) {
                    C.TRACK_TYPE_AUDIO -> audio += TrackOption("a$gi:$ti", langName(f.language, f.label, "Áudio ${audio.size + 1}"), audioDetail(f), sel, g.type, gi, ti, f.language, f.id)
                    C.TRACK_TYPE_TEXT -> subs += TrackOption("t$gi:$ti", langName(f.language, f.label?.substringBefore(" · "), "Legenda ${subs.size + 1}"), if (f.id?.contains("addon:") == true || f.label?.contains("complemento") == true) "Complemento" else "Embutida", sel, g.type, gi, ti, f.language, f.id)
                    C.TRACK_TYPE_VIDEO -> if (f.height > 0) video += TrackOption("v$gi:$ti", "${f.height}p", if (f.bitrate > 0) "%.1f Mbps".format(f.bitrate / 1e6) else "", sel, g.type, gi, ti)
                }
            }
        }
        val anySub = subs.any { it.selected }
        _ui.update { it.copy(audio = audio, subs = subs, video = video.distinctBy { v -> v.label }.sortedByDescending { v -> v.label.removeSuffix("p").toIntOrNull() ?: 0 }, subsOff = !anySub) }
        pendingSub?.let { fid ->
            subs.firstOrNull { it.fid?.contains(fid) == true }?.let { opt ->
                pendingSub = null
                _ui.update { it.copy(subLoading = null) }
                if (!opt.selected) selectTrack(opt)
            }
        }
    }

    private fun audioDetail(f: Format): String {
        val ch = when (f.channelCount) { 1 -> "Mono"; 2 -> "Estéreo"; 6 -> "5.1"; 8 -> "7.1"; else -> if (f.channelCount > 0) "${f.channelCount}ch" else "" }
        val codec = when {
            f.sampleMimeType?.contains("eac3") == true -> "E-AC3"
            f.sampleMimeType?.contains("ac3") == true -> "AC3"
            f.sampleMimeType?.contains("dts") == true -> "DTS"
            f.sampleMimeType?.contains("truehd") == true -> "TrueHD"
            f.sampleMimeType?.contains("opus") == true -> "Opus"
            f.sampleMimeType?.contains("mp4a") == true || f.sampleMimeType?.contains("aac") == true -> "AAC"
            else -> ""
        }
        return listOf(codec, ch).filter { it.isNotEmpty() }.joinToString(" · ")
    }

    private fun langName(lang: String?, label: String?, fallback: String): String {
        if (!label.isNullOrBlank() && lang.isNullOrBlank()) return label
        val l = lang?.lowercase() ?: return label ?: fallback
        val name = when (l.substringBefore('-')) {
            "pt", "por", "pob" -> if (l.contains("br") || l == "pob") "Português (Brasil)" else "Português"
            "en", "eng" -> "English"; "es", "spa" -> "Español"; "fr", "fre", "fra" -> "Français"
            "de", "ger", "deu" -> "Deutsch"; "it", "ita" -> "Italiano"; "ja", "jpn" -> "日本語"
            "ko", "kor" -> "한국어"; "zh", "chi", "zho" -> "中文"; "ru", "rus" -> "Русский"
            "und" -> label ?: fallback
            else -> java.util.Locale.forLanguageTag(l).getDisplayLanguage(java.util.Locale("pt", "BR")).replaceFirstChar { it.uppercase() }.ifBlank { l }
        }
        return if (!label.isNullOrBlank() && label != name && !label.equals(l, true)) "$name · $label" else name
    }

    fun selectTrack(opt: TrackOption?) {
        val p = exo ?: return
        val ts = p.trackSelector as? DefaultTrackSelector ?: return
        val type = opt?.type ?: C.TRACK_TYPE_TEXT
        val b = ts.buildUponParameters()
        if (opt == null) {
            b.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
        } else {
            val group = p.currentTracks.groups.getOrNull(opt.groupIndex) ?: return
            b.setTrackTypeDisabled(type, false)
            b.setOverrideForType(TrackSelectionOverride(group.mediaTrackGroup, opt.trackIndex))
        }
        ts.setParameters(b)
    }

    fun autoQuality() {
        val p = exo ?: return
        val ts = p.trackSelector as? DefaultTrackSelector ?: return
        ts.setParameters(ts.buildUponParameters().clearOverridesOfType(C.TRACK_TYPE_VIDEO))
    }

    private fun describe(e: PlaybackException): String = when (e.errorCode) {
        PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS -> "O servidor de vídeo recusou o acesso. Escolha outra fonte."
        PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED, PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT ->
            "Falha de conexão com o servidor de vídeo. Verifique a internet e tente novamente."
        PlaybackException.ERROR_CODE_IO_FILE_NOT_FOUND -> "O vídeo não foi encontrado no servidor."
        PlaybackException.ERROR_CODE_PARSING_CONTAINER_MALFORMED, PlaybackException.ERROR_CODE_PARSING_MANIFEST_MALFORMED,
        PlaybackException.ERROR_CODE_PARSING_CONTAINER_UNSUPPORTED -> "Formato de vídeo não suportado. Escolha outra fonte."
        PlaybackException.ERROR_CODE_DECODER_INIT_FAILED, PlaybackException.ERROR_CODE_DECODING_FAILED,
        PlaybackException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED, PlaybackException.ERROR_CODE_DECODING_FORMAT_EXCEEDS_CAPABILITIES ->
            "Seu aparelho não decodifica este vídeo (codec). Tente uma versão 1080p/H.264."
        PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW -> "A transmissão ao vivo avançou. Toque para tentar novamente."
        else -> e.cause?.message?.takeIf { it.length < 140 && Regex("[a-zà-ú]{4}").containsMatchIn(it) } ?: "Não foi possível reproduzir esta fonte. Tente outra."
    }
}

/** Routes torrent:// to the torrent engine and everything else to the HTTP/file stack. */
private class SchemeSwitchingDataSource(private val normal: DataSource, private val torrent: DataSource) : DataSource {
    private var current: DataSource? = null
    override fun addTransferListener(transferListener: TransferListener) {
        normal.addTransferListener(transferListener); torrent.addTransferListener(transferListener)
    }
    override fun open(dataSpec: DataSpec): Long {
        val ds = if (dataSpec.uri.scheme == "torrent") torrent else normal
        current = ds
        return ds.open(dataSpec)
    }
    override fun read(buffer: ByteArray, offset: Int, length: Int): Int = current!!.read(buffer, offset, length)
    override fun getUri(): Uri? = current?.uri
    override fun getResponseHeaders(): Map<String, List<String>> = current?.responseHeaders ?: emptyMap()
    override fun close() { current?.close(); current = null }
}
