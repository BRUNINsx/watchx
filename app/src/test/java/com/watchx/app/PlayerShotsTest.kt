package com.watchx.app

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.watchx.app.cast.CastConn
import com.watchx.app.cast.CastDevice
import com.watchx.app.cast.CastKind
import com.github.takahirom.roborazzi.captureRoboImage
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.core.Video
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

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w891dp-h411dp-land-xxhdpi")
class PlayerShotsTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()
    private val out = System.getProperty("user.dir") + "/../screens/"

    private fun shot(name: String, waitMs: Long = 1200) {
        val end = System.currentTimeMillis() + waitMs
        while (System.currentTimeMillis() < end) { rule.mainClock.advanceTimeBy(100); Thread.sleep(50) }
        rule.waitForIdle()
        rule.onRoot().captureRoboImage(out + name + ".png")
    }

    @Test
    fun player() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        val meta = Meta(
            id = "tt0903747", type = "series", name = "Breaking Bad",
            videos = listOf(Video("tt0903747:1:1", "Piloto", 1, 1), Video("tt0903747:1:2", "O Gato Está no Saco", 1, 2)),
        )
        val sel = Selection(meta, jsonOf("url" to "https://example.invalid/a.mkv", "name" to "Addon", "title" to "Breaking.Bad.S01E01.1080p.WEB"), "tt0903747:1:1")
        app.showIntro = false
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        rule.runOnUiThread {
            app.navigate(Route.Player)
            app.player.debugUi {
                it.copy(
                    selection = sel, meta = meta, mode = PlayMode.Exo, loading = false, playing = false, duration = 3_480_000,
                    subs = listOf(TrackOption("t1", "Português", "Complemento", true, 3, 0, 0), TrackOption("t2", "Inglês", "Embutida", false, 3, 1, 0)),
                    audio = listOf(TrackOption("a1", "Inglês", "5.1 · E-AC3", true, 1, 2, 0), TrackOption("a2", "Português", "Estéreo · AAC", false, 1, 3, 0)),
                    resumedFrom = 754_000,
                )
            }
        }
        shot("15-player-landscape", 1500)
        rule.runOnUiThread { app.player.debugUi { it.copy(loading = true, phase = "Conectando ao torrent…", isTorrent = false) } }
        shot("16-player-loading", 1200)
        rule.runOnUiThread { app.player.debugUi { it.copy(loading = false, error = "A fonte recusou a conexão (403). Ela pode ter expirado.") } }
        shot("17-player-error", 1200)
        rule.runOnUiThread { app.player.debugUi { it.copy(error = null, casting = "TV da Sala", castReady = true, playing = true) } }
        shot("18-player-casting", 1500)
        rule.onNodeWithTag("cast-btn").performClick()
        rule.mainClock.advanceTimeBy(400)
        rule.waitForIdle()
        rule.runOnUiThread {
            Graph.cast.debugState(
                listOf(
                    CastDevice("cast:1", "TV da Sala", CastKind.Chromecast, "Chromecast"),
                    CastDevice("dlna:2", "[TV] Samsung 7 Series (55)", CastKind.Dlna, "Samsung Electronics UN55"),
                    CastDevice("dlna:3", "Kodi (quarto)", CastKind.Dlna, "XBMC Foundation Kodi"),
                ),
                CastConn(CastDevice("cast:1", "TV da Sala", CastKind.Chromecast, "Chromecast"), connecting = false),
                scanning = true,
            )
        }
        shot("19-cast-sheet", 1500)
    }
}
