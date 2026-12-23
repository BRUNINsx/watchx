package com.watchx.app

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onRoot
import com.github.takahirom.roborazzi.captureRoboImage
import com.watchx.app.cast.CastKind
import com.watchx.app.cast.RemoteMedia
import com.watchx.app.cast.RemoteTarget
import com.watchx.app.core.AniSkip
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.core.jsonOf
import com.watchx.app.player.PlayMode
import com.watchx.app.player.SkipOffer
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tab
import com.watchx.app.ui.WatchXRoot
import com.watchx.app.ui.theme.WatchXTheme
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** 1.3: skip openings, next episode from Continuar assistindo, picking the TV back up after the app closed. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w891dp-h411dp-land-xxhdpi")
class SkipCastTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()
    private val out = System.getProperty("user.dir") + "/../screens/"

    private fun idle(ms: Long) {
        val end = System.currentTimeMillis() + ms
        while (System.currentTimeMillis() < end) { rule.mainClock.advanceTimeBy(100); Thread.sleep(50) }
        rule.waitForIdle()
    }
    private fun shot(name: String, waitMs: Long = 1200) { idle(waitMs); rule.onRoot().captureRoboImage(out + name + ".png") }

    private val series = Meta(id = "tt0903747", type = "series", name = "Breaking Bad", releaseInfo = "2008–2013", genres = listOf("Drama", "Crime"))
    private val src = jsonOf("url" to "https://example.invalid/bb.s01e02.mp4", "name" to "Fonte A\n1080p", "title" to "Breaking.Bad.S01E02.1080p")

    /** Real AniSkip + ani.zip: Kitsu ids, IMDb ids of anime, and nothing for a non-anime series. */
    @Test
    fun aniSkipReal() = runBlocking {
        val a = AniSkip(Graph.http)
        val bebop = a.segments(Meta(id = "kitsu:1", type = "series", name = "Cowboy Bebop"), "kitsu:1:1", 1_491_000)
        println("bebop " + bebop)
        val op = bebop.firstOrNull { it.type == "op" }
        assertNotNull("abertura de Cowboy Bebop", op)
        assertTrue(op!!.start in 40_000..80_000 && op.end in 120_000..170_000)
        val aot = a.segments(Meta(id = "tt2560140", type = "series", name = "Attack on Titan", genres = listOf("Animation", "Action")), "tt2560140:1:1", 1_442_000)
        println("aot " + aot)
        assertEquals("uma abertura só (sem a versão mista sobreposta)", 1, aot.count { it.type == "op" })
        assertTrue("abertura de Attack on Titan pelo IMDb", aot.first { it.type == "op" }.start in 120_000..140_000)
        val bb = a.segments(series, "tt0903747:1:2", 2_900_000)
        assertTrue("série que não é anime não consulta", bb.isEmpty())
    }

    /** Opening from Continuar assistindo (no episode list): the list is fetched and Próximo episódio appears. */
    @Test
    fun nextFromHistory() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        app.showIntro = false
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        val sel = Selection(series, src, "tt0903747:1:2")
        rule.runOnUiThread { app.play(sel, 60_000) }
        var next: String? = null
        val end = System.currentTimeMillis() + 20_000
        while (System.currentTimeMillis() < end && next == null) {
            idle(400)
            next = app.nextEpisode()?.id
        }
        println("next = $next")
        assertEquals("tt0903747:1:3", next)
        rule.runOnUiThread { app.player.stop(); app.back() }
    }

    private class FakeTv(override val name: String) : RemoteTarget {
        override val kind = CastKind.Chromecast
        var pos = 754_000L
        var playing = true
        var loaded: RemoteMedia? = null
        override suspend fun load(media: RemoteMedia, startMs: Long, play: Boolean) { loaded = media; pos = startMs; playing = play }
        override fun play() { playing = true }
        override fun pause() { playing = false }
        override fun seek(ms: Long) { pos = ms }
        override fun position() = pos
        override fun duration() = 2_880_000L
        override fun isPlaying() = playing
        override fun isBuffering() = false
        override fun isEnded() = false
        override fun stop() {}
    }

    /** The TV kept playing after the app closed: the app picks it up and Continuar assistindo opens the TV controls. */
    @Test
    fun pickUpTv() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        app.showIntro = false
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        val sel = Selection(series, src, "tt0903747:1:2")
        rule.runOnUiThread {
            app.player.stop()
            Graph.store.progress(sel, 700_000, 2_880_000)
            app.goTab(Tab.Home)
        }
        val tv = FakeTv("TV da sala")
        val tag = org.json.JSONObject().put("k", sel.key).put("v", sel.videoId).put("m", sel.media.key).toString()
        rule.runOnUiThread { app.adoptCast(tv, tag) }
        idle(1500)
        val u = app.player.ui.value
        assertEquals("TV da sala", u.casting)
        assertEquals(sel.key, u.selection?.key)
        assertTrue(app.player.isAdopted)
        shot("40-home-tv-minibar", 1500)
        // Continuar assistindo: opens the controls of the TV, nothing reloads.
        rule.runOnUiThread { app.play(sel) }
        idle(600)
        assertEquals(Route.Player, app.route)
        assertTrue(app.player.isAdopted)
        assertEquals(null, tv.loaded)
        shot("41-player-on-tv", 2500)
        // Próximo episódio also appears while on the TV once the list arrives.
        val end = System.currentTimeMillis() + 20_000
        while (System.currentTimeMillis() < end && app.nextEpisode() == null) idle(400)
        assertEquals("tt0903747:1:3", app.nextEpisode()?.id)
        rule.runOnUiThread { app.player.stop(); app.back() }
    }

    /** Continuar assistindo: one card per series; an episode watched to the credits (or left with Próximo) leaves the row. */
    @Test
    fun continueOneCard() {
        val store = Graph.store
        rule.runOnUiThread { if (store.profile == null) store.create("Ana") }
        rule.runOnUiThread {
            store.clearHistory()
            val e1 = Selection(series, src, "tt0903747:1:1")
            val e2 = Selection(series, src, "tt0903747:1:2")
            val e3 = Selection(series, src, "tt0903747:1:3")
            store.progress(e1, 2_780_000, 2_900_000) // credits: under 2.5 min left
            store.progress(e2, 600_000, 2_900_000)
            var cw = store.profile!!.continueWatching
            assertEquals(1, cw.size)
            assertEquals("tt0903747:1:2", cw[0].parsed?.videoId)
            store.progress(e3, 120_000, 2_900_000)
            cw = store.profile!!.continueWatching
            assertEquals("um card por série", 1, cw.size)
            assertEquals("tt0903747:1:3", cw[0].parsed?.videoId)
            // Left with Próximo at 70%: marked watched, and a later save in the credits keeps it.
            store.progress(e3, 2_000_000, 2_900_000)
            store.markDone(e3)
            store.progress(e3, 2_010_000, 2_900_000)
            assertTrue(store.profile!!.continueWatching.isEmpty())
            assertTrue(store.profile!!.progressFor("tt0903747:1:3", "series")!!.finished)
            // Started over from the beginning: back in the row.
            store.progress(e3, 30_000, 2_900_000)
            assertEquals(1, store.profile!!.continueWatching.size)
            // A movie in between stays its own card.
            val movie = Meta(id = "tt1375666", type = "movie", name = "A Origem")
            store.progress(Selection(movie, src, "tt1375666"), 1_000_000, 8_880_000)
            assertEquals(2, store.profile!!.continueWatching.size)
            store.clearHistory()
        }
    }

    @Test
    fun skipButton() {
        val app = Graph.app
        rule.runOnUiThread { if (Graph.store.profile == null) Graph.store.create("Ana") }
        app.showIntro = false
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        val anime = Meta(id = "kitsu:1", type = "series", name = "Cowboy Bebop", releaseInfo = "1998")
        val sel = Selection(anime, src, "kitsu:1:1")
        rule.runOnUiThread {
            app.navigate(Route.Player)
            app.player.debugUi {
                it.copy(selection = sel, meta = anime, mode = PlayMode.Exo, loading = false, playing = true, duration = 1_491_000,
                    skipOffer = SkipOffer("Pular abertura", 145_000, "op", "k|op|57000"))
            }
        }
        shot("42-skip-opening", 5000)
        rule.runOnUiThread {
            app.player.debugUi { it.copy(skipOffer = SkipOffer("Pular encerramento", 1_480_000, "ed", "k|ed")) }
        }
        shot("43-skip-ending", 1500)
        rule.runOnUiThread { app.player.debugUi { it.copy(skipOffer = null) } ; app.back(); app.player.stop() }
    }
}
