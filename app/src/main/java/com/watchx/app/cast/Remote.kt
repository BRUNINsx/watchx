package com.watchx.app.cast

import android.os.Looper
import android.os.SystemClock

/** What the TV receives. URLs are already reachable from the local network. */
data class RemoteMedia(
    val url: String,
    val mime: String,
    val title: String,
    val subtitle: String?,
    val poster: String?,
    val subs: List<RemoteSub>,
    val live: Boolean = false,
    /** Which WatchX video this is, so the app can pick the TV back up after it was closed. */
    val tag: String? = null,
)

data class RemoteSub(val url: String, val srtUrl: String, val lang: String, val label: String)

/** A playback device (Chromecast, Smart TV…) controlled from the player. */
interface RemoteTarget {
    val name: String
    val kind: CastKind
    /** Loads the media; throws with a user-facing message on failure. */
    suspend fun load(media: RemoteMedia, startMs: Long, play: Boolean)
    fun play()
    fun pause()
    fun seek(ms: Long)
    fun position(): Long
    fun duration(): Long
    fun isPlaying(): Boolean
    fun isBuffering(): Boolean
    fun isEnded(): Boolean
    fun stop()
    /** The [RemoteMedia.tag] of what the TV is playing now, when known. */
    fun nowPlayingTag(): String? = null
    /** Something is loaded on the TV (playing or paused). */
    fun hasMedia(): Boolean = true
}

enum class CastKind { Chromecast, Dlna }

/** Thread-safe position snapshot extrapolated while playing. */
abstract class SnapshotTarget : RemoteTarget {
    @Volatile protected var snapPos = 0L
    @Volatile protected var snapAt = 0L
    @Volatile protected var snapPlaying = false
    @Volatile protected var snapDuration = 0L
    @Volatile protected var snapBuffering = false
    @Volatile protected var snapEnded = false

    protected fun snap(pos: Long, playing: Boolean) {
        snapPos = pos; snapAt = SystemClock.elapsedRealtime(); snapPlaying = playing
    }

    protected fun extrapolated(): Long {
        val p = snapPos
        return if (snapPlaying && !snapBuffering) p + (SystemClock.elapsedRealtime() - snapAt) else p
    }

    protected fun onMain() = Looper.myLooper() == Looper.getMainLooper()

    override fun duration(): Long = snapDuration
    override fun isPlaying(): Boolean = snapPlaying
    override fun isBuffering(): Boolean = snapBuffering
    override fun isEnded(): Boolean = snapEnded
}
