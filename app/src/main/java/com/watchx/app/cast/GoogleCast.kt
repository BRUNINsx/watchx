package com.watchx.app.cast

import android.content.Context
import android.net.Uri
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaLoadRequestData
import com.google.android.gms.cast.MediaMetadata
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.MediaStatus
import com.google.android.gms.cast.MediaTrack
import com.google.android.gms.cast.TextTrackStyle
import com.google.android.gms.cast.framework.CastOptions
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.OptionsProvider
import com.google.android.gms.cast.framework.SessionProvider
import com.google.android.gms.cast.framework.media.CastMediaOptions
import com.google.android.gms.cast.framework.media.NotificationOptions
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.google.android.gms.common.api.PendingResult
import com.google.android.gms.common.api.Result
import com.google.android.gms.common.images.WebImage
import com.watchx.app.MainActivity
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlin.coroutines.resume

/** Google Cast setup: the Default Media Receiver plays plain URLs, HLS and DASH. */
class CastOptionsProvider : OptionsProvider {
    override fun getCastOptions(context: Context): CastOptions {
        val notification = NotificationOptions.Builder().setTargetActivityClassName(MainActivity::class.java.name).build()
        return CastOptions.Builder()
            .setReceiverApplicationId(CastMediaControlIntent.DEFAULT_MEDIA_RECEIVER_APPLICATION_ID)
            .setCastMediaOptions(
                CastMediaOptions.Builder()
                    .setNotificationOptions(notification)
                    .setExpandedControllerActivityClassName(MainActivity::class.java.name)
                    .build()
            )
            .setStopReceiverApplicationWhenEndingSession(true)
            // Pick the TV back up when the app is opened again while it still plays.
            .setResumeSavedSession(true)
            .build()
    }

    override fun getAdditionalSessionProviders(context: Context): List<SessionProvider>? = null
}

/** A connected Chromecast / Google TV / Cast-enabled TV. Every call must run on the main thread. */
class ChromecastTarget(private val session: CastSession, override val name: String, private val onChange: () -> Unit) : SnapshotTarget() {
    override val kind = CastKind.Chromecast
    private val client: RemoteMediaClient? get() = session.remoteMediaClient

    private val callback = object : RemoteMediaClient.Callback() {
        override fun onStatusUpdated() { refresh(); onChange() }
    }
    private val progress = RemoteMediaClient.ProgressListener { p, d -> snap(p, client?.isPlaying == true); if (d > 0) snapDuration = d }

    init {
        client?.registerCallback(callback)
        client?.addProgressListener(progress, 1000)
    }

    private fun refresh() {
        val c = client ?: return
        val st = c.mediaStatus
        snapBuffering = c.isBuffering || c.isLoadingNextItem
        snapEnded = st?.playerState == MediaStatus.PLAYER_STATE_IDLE && st.idleReason == MediaStatus.IDLE_REASON_FINISHED
        snap(c.approximateStreamPosition, c.isPlaying || (c.isBuffering && st?.playerState != MediaStatus.PLAYER_STATE_PAUSED))
        c.streamDuration.takeIf { it > 0 }?.let { snapDuration = it }
    }

    override suspend fun load(media: RemoteMedia, startMs: Long, play: Boolean) = withContext(Dispatchers.Main) {
        val c = client ?: throw IllegalStateException("O Chromecast desconectou.")
        val meta = MediaMetadata(MediaMetadata.MEDIA_TYPE_MOVIE).apply {
            putString(MediaMetadata.KEY_TITLE, media.title)
            media.subtitle?.let { putString(MediaMetadata.KEY_SUBTITLE, it) }
            media.poster?.takeIf { it.startsWith("http") }?.let { addImage(WebImage(Uri.parse(it))) }
        }
        val tracks = media.subs.mapIndexed { i, s ->
            MediaTrack.Builder(i + 1L, MediaTrack.TYPE_TEXT)
                .setName(s.label).setSubtype(MediaTrack.SUBTYPE_SUBTITLES)
                .setContentId(s.url).setContentType("text/vtt").setLanguage(s.lang)
                .build()
        }
        val style = TextTrackStyle().apply {
            foregroundColor = 0xFFFFFFFF.toInt()
            backgroundColor = 0x00000000
            edgeType = TextTrackStyle.EDGE_TYPE_OUTLINE
            edgeColor = 0xFF000000.toInt()
            fontScale = 1.1f
            fontGenericFamily = TextTrackStyle.FONT_FAMILY_SANS_SERIF
        }
        val info = MediaInfo.Builder(media.url)
            .apply { media.tag?.let { setCustomData(org.json.JSONObject().put("watchx", it)) } }
            .setStreamType(if (media.live) MediaInfo.STREAM_TYPE_LIVE else MediaInfo.STREAM_TYPE_BUFFERED)
            .setContentType(media.mime)
            .setMetadata(meta)
            .setMediaTracks(tracks)
            .setTextTrackStyle(style)
            .build()
        val req = MediaLoadRequestData.Builder()
            .setMediaInfo(info)
            .setAutoplay(play)
            .setCurrentTime(startMs.coerceAtLeast(0))
            .apply { if (tracks.isNotEmpty()) setActiveTrackIds(longArrayOf(1L)) }
            .build()
        snap(startMs, play)
        val r = c.load(req).await()
        if (!r.status.isSuccess) throw IllegalStateException("O Chromecast não conseguiu abrir este vídeo (formato não suportado?).")
        refresh()
    }

    /** Reads the TV state now (used when picking up a session that was already running). */
    fun sync() = refresh()
    fun hasStatus() = client?.mediaStatus != null

    override fun nowPlayingTag(): String? = runCatching { client?.mediaInfo?.customData?.optString("watchx")?.takeIf { it.isNotBlank() } }.getOrNull()

    override fun hasMedia(): Boolean {
        val st = client?.mediaStatus ?: return false
        return st.playerState == MediaStatus.PLAYER_STATE_PLAYING || st.playerState == MediaStatus.PLAYER_STATE_PAUSED ||
            st.playerState == MediaStatus.PLAYER_STATE_BUFFERING || st.playerState == MediaStatus.PLAYER_STATE_LOADING
    }

    override fun play() { client?.play(); snap(position(), true) }
    override fun pause() { client?.pause(); snap(position(), false) }
    override fun seek(ms: Long) {
        client?.seek(MediaSeekOptions.Builder().setPosition(ms.coerceAtLeast(0)).build())
        snap(ms, snapPlaying)
    }

    override fun position(): Long {
        if (!onMain()) return extrapolated()
        val c = client ?: return extrapolated()
        if (c.mediaStatus == null) return extrapolated()
        val p = c.approximateStreamPosition
        snap(p, c.isPlaying)
        return p
    }

    override fun stop() {
        runCatching {
            client?.unregisterCallback(callback)
            client?.removeProgressListener(progress)
        }
    }
}

suspend fun <R : Result> PendingResult<R>.await(): R = suspendCancellableCoroutine { cont ->
    setResultCallback { r -> if (cont.isActive) cont.resume(r) }
    cont.invokeOnCancellation { runCatching { cancel() } }
}
