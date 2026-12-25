package com.watchx.app

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.github.takahirom.roborazzi.captureRoboImage
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.core.StreamResult
import com.watchx.app.core.SubtitleInfo
import com.watchx.app.core.jsonOf
import com.watchx.app.player.PlayMode
import com.watchx.app.player.TrackOption
import com.watchx.app.ui.Route
import com.watchx.app.ui.WatchXRoot
import com.watchx.app.ui.theme.WatchXTheme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Screens added in 1.2: source switching in the player, audio/subtitles sheet, current source on details. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w891dp-h411dp-land-xxhdpi")
class RefineShotsTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()
    private val out = System.getProperty("user.dir") + "/../screens/"

    private fun shot(name: String, waitMs: Long = 1200) {
        val end = System.currentTimeMillis() + waitMs
        while (System.currentTimeMillis() < end) { rule.mainClock.advanceTimeBy(100); Thread.sleep(50) }
        rule.waitForIdle()
        rule.onRoot().captureRoboImage(out + name + ".png")
    }

    private val meta = Meta(id = "tt1375666", type = "movie", name = "A Origem", releaseInfo = "2010")
    private val current = jsonOf("url" to "https://example.invalid/inception.1080p.mkv", "name" to "Fonte A\n1080p", "title" to "Inception.2010.1080p.BluRay.x264\n💾 2.1 GB")
    private val streams = StreamResult(
        sources = listOf(
            current,
            jsonOf("url" to "https://example.invalid/inception.dual.mp4", "name" to "Fonte B\n1080p", "title" to "A.Origem.2010.1080p.DUAL.Dublado.mp4\n💾 1.9 GB"),
            jsonOf("infoHash" to "0123456789abcdef0123456789abcdef01234567", "name" to "Torrent\n4K", "title" to "Inception.2010.2160p.UHD.HDR.x265\n👤 312 💾 18.2 GB"),
            jsonOf("infoHash" to "1123456789abcdef0123456789abcdef01234567", "name" to "Torrent\n720p", "title" to "Inception.2010.720p.WEB\n👤 4 💾 900 MB"),
        ),
        subtitles = emptyList(), errors = emptyList(), consulted = listOf("Fonte A", "Fonte B", "Torrent"), responded = listOf("Fonte A"),
    )

    private fun subs() = listOf(
        SubtitleInfo("https://example.invalid/1.srt", "pob", "1", "Inception.2010.1080p.BluRay.x264.srt"),
        SubtitleInfo("https://example.invalid/2.srt", "por", "2", "Inception (2010) PT"),
        SubtitleInfo("https://example.invalid/3.srt", "eng", "3", "Inception.2010.1080p.BluRay.x264-SPARKS.eng.srt"),
        SubtitleInfo("https://example.invalid/4.srt", "spa", "4", "Inception.2010.spa.srt"),
        SubtitleInfo("https://example.invalid/5.srt", "fre", "5", "Inception.FR.srt"),
    )

    @Test
    fun refine() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        app.showIntro = false
        app.debugStreams = streams
        val sel = Selection(meta, current, "tt1375666")
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        rule.runOnUiThread {
            app.navigate(Route.Player)
            app.player.debugUi {
                it.copy(
                    selection = sel, meta = meta, mode = PlayMode.Exo, loading = false, playing = false, duration = 8_880_000,
                    subs = listOf(TrackOption("t9", "Inglês", "Embutida", false, 3, 1, 0, "en", "2")),
                    audio = listOf(TrackOption("a1", "English", "5.1 · AC3", true, 1, 2, 0, "en", "1")),
                    addonSubs = subs(), subsSearched = true,
                )
            }
        }
        shot("20-player-controls", 1300)
        rule.onNodeWithTag("cc-btn").performClick()
        shot("21-audio-subs-sheet", 1300)
        rule.onNodeWithTag("dub-sources").performClick()
        shot("22-sources-dub", 1500)
    }

    @Test
    fun errorAndStall() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        app.showIntro = false
        app.debugStreams = streams
        val sel = Selection(meta, current, "tt1375666")
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        rule.runOnUiThread {
            app.navigate(Route.Player)
            app.player.debugUi { it.copy(selection = sel, meta = meta, mode = PlayMode.Exo, loading = false, error = "O servidor de vídeo recusou o acesso. Escolha outra fonte.") }
        }
        shot("23-player-error", 1200)
        rule.runOnUiThread { app.player.debugUi { it.copy(error = null, buffering = true, playing = true) } }
        shot("24-player-stall", 8200)
        rule.onNodeWithTag("stall-chip").performClick()
        shot("25-sources-switch", 1500)
    }

    @Test
    @Config(qualifiers = "w411dp-h891dp-port-xxhdpi")
    fun detailsCurrentSource() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        app.showIntro = false
        val sel = Selection(meta, current, "tt1375666")
        rule.runOnUiThread { Graph.store.progress(sel, 3_120_000, 8_880_000) }
        app.debugStreams = streams
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        rule.runOnUiThread { app.navigate(Route.Details(meta)) }
        shot("26-details-current-source", 2500)
    }
}
