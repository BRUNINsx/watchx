package com.watchx.app.player

import android.graphics.Color as AColor
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.annotation.OptIn
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.res.ResourcesCompat
import androidx.media3.common.util.UnstableApi
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.CaptionStyleCompat
import androidx.media3.ui.PlayerView
import androidx.media3.ui.SubtitleView
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.PlayerConstants
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.YouTubePlayer
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.listeners.AbstractYouTubePlayerListener
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.options.IFramePlayerOptions
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.utils.YouTubePlayerTracker
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.views.YouTubePlayerView
import com.watchx.app.R
import com.watchx.app.core.s

fun resizeModeFor(i: Int) = when (i) {
    1 -> AspectRatioFrameLayout.RESIZE_MODE_ZOOM
    2 -> AspectRatioFrameLayout.RESIZE_MODE_FILL
    else -> AspectRatioFrameLayout.RESIZE_MODE_FIT
}

/** The video itself: ExoPlayer's surface or the YouTube iframe, nothing else. */
@OptIn(UnstableApi::class)
@Composable
fun VideoSurface(controller: PlayerController, resizeMode: Int, subtitleScale: Float, subtitleLift: Float, modifier: Modifier = Modifier) {
    val ui by controller.ui.collectAsState()
    Box(modifier.background(Color.Black), contentAlignment = Alignment.Center) {
        when (ui.mode) {
            PlayMode.Exo -> AndroidView(
                factory = { ctx ->
                    PlayerView(ctx).apply {
                        useController = false
                        setShutterBackgroundColor(AColor.BLACK)
                        setKeepContentOnPlayerReset(true)
                        setShowBuffering(PlayerView.SHOW_BUFFERING_NEVER)
                        layoutParams = FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
                        subtitleView?.apply {
                            setApplyEmbeddedStyles(false)
                            setApplyEmbeddedFontSizes(false)
                            setStyle(
                                CaptionStyleCompat(
                                    AColor.WHITE, AColor.TRANSPARENT, AColor.TRANSPARENT, CaptionStyleCompat.EDGE_TYPE_OUTLINE,
                                    0xE6000000.toInt(), ResourcesCompat.getFont(ctx, R.font.manrope),
                                )
                            )
                        }
                        player = controller.exo
                    }
                },
                update = { v ->
                    if (v.player !== controller.exo) v.player = controller.exo
                    v.resizeMode = resizeModeFor(resizeMode)
                    v.subtitleView?.setFractionalTextSize(SubtitleView.DEFAULT_TEXT_SIZE_FRACTION * 1.08f * subtitleScale)
                    v.subtitleView?.setBottomPaddingFraction(SubtitleView.DEFAULT_BOTTOM_PADDING_FRACTION + subtitleLift)
                    ui.generation
                },
                onRelease = { it.player = null },
                modifier = Modifier.fillMaxSize(),
            )
            PlayMode.Youtube -> YoutubeSurface(controller, ui.selection?.let { it.source.s("ytId") ?: it.media.id } ?: "", ui.generation)
            PlayMode.None -> Unit
        }
    }
}

private class YtBridge(val player: YouTubePlayer, val tracker: YouTubePlayerTracker) : YoutubeBridge {
    var videoId = ""
    override fun play() = player.play()
    override fun pause() = player.pause()
    override fun seek(ms: Long) = player.seekTo(ms / 1000f)
    override fun position(): Long = (tracker.currentSecond * 1000).toLong()
    override fun duration(): Long = (tracker.videoDuration * 1000).toLong()
    override fun isPlaying(): Boolean = tracker.state == PlayerConstants.PlayerState.PLAYING || tracker.state == PlayerConstants.PlayerState.BUFFERING
}

@Composable
private fun YoutubeSurface(controller: PlayerController, videoId: String, generation: Int) {
    val holder = remember { arrayOfNulls<YtBridge>(1) }
    LaunchedEffect(generation, videoId) {
        val b = holder[0] ?: return@LaunchedEffect
        if (videoId.isNotEmpty() && b.videoId != videoId) {
            b.videoId = videoId
            b.player.cueVideo(videoId, 0f)
            controller.ytReady()
        }
    }
    DisposableEffect(Unit) {
        onDispose { if (controller.youtube === holder[0]) controller.youtube = null }
    }
    AndroidView(
        factory = { ctx ->
            YouTubePlayerView(ctx).apply {
                enableAutomaticInitialization = false
                layoutParams = FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
                val tracker = YouTubePlayerTracker()
                val options = IFramePlayerOptions.Builder(ctx).controls(0).rel(0).ivLoadPolicy(3).ccLoadPolicy(0).fullscreen(0).modestBranding(1).langPref("pt").build()
                initialize(object : AbstractYouTubePlayerListener() {
                    override fun onReady(youTubePlayer: YouTubePlayer) {
                        youTubePlayer.addListener(tracker)
                        val b = YtBridge(youTubePlayer, tracker)
                        holder[0] = b
                        controller.youtube = b
                        val id = controller.ui.value.selection?.let { it.source.s("ytId") ?: it.media.id } ?: return
                        b.videoId = id
                        youTubePlayer.cueVideo(id, 0f)
                        controller.ytReady()
                    }

                    override fun onStateChange(youTubePlayer: YouTubePlayer, state: PlayerConstants.PlayerState) {
                        when (state) {
                            PlayerConstants.PlayerState.PLAYING -> controller.ytState(playing = true, buffering = false, ended = false)
                            PlayerConstants.PlayerState.BUFFERING -> controller.ytState(playing = true, buffering = true, ended = false)
                            PlayerConstants.PlayerState.PAUSED, PlayerConstants.PlayerState.VIDEO_CUED -> controller.ytState(playing = false, buffering = false, ended = false)
                            PlayerConstants.PlayerState.ENDED -> controller.ytState(playing = false, buffering = false, ended = true)
                            else -> Unit
                        }
                    }

                    override fun onError(youTubePlayer: YouTubePlayer, error: PlayerConstants.PlayerError) {
                        controller.ytError(
                            when (error) {
                                PlayerConstants.PlayerError.VIDEO_NOT_PLAYABLE_IN_EMBEDDED_PLAYER -> "O dono desse vídeo não permite que ele toque fora do YouTube."
                                PlayerConstants.PlayerError.VIDEO_NOT_FOUND -> "Esse vídeo não existe ou é privado."
                                else -> "O YouTube não conseguiu tocar esse vídeo."
                            }
                        )
                    }
                }, true, options)
            }
        },
        onRelease = { it.release() },
        modifier = Modifier.fillMaxSize(),
    )
}
