package com.watchx.app

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onRoot
import com.github.takahirom.roborazzi.captureRoboImage
import com.watchx.app.core.Meta
import com.watchx.app.core.Selection
import com.watchx.app.ui.OPEN_MOVIES
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tab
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
@Config(sdk = [35], qualifiers = "w411dp-h891dp-xxhdpi")
class ScreensTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    private val out = System.getProperty("user.dir") + "/../screens/"

    private fun shot(name: String, waitMs: Long = 1500) {
        val end = System.currentTimeMillis() + waitMs
        while (System.currentTimeMillis() < end) { rule.mainClock.advanceTimeBy(100); Thread.sleep(60) }
        rule.waitForIdle()
        rule.onRoot().captureRoboImage(out + name + ".png")
    }

    /** A colorful square standing in for a gallery picture. */
    private fun fakePhoto(): String {
        val size = 384
        val bmp = android.graphics.Bitmap.createBitmap(size, size, android.graphics.Bitmap.Config.ARGB_8888)
        val c = android.graphics.Canvas(bmp)
        val p = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
        p.shader = android.graphics.LinearGradient(0f, 0f, size.toFloat(), size.toFloat(), 0xFFF0B6C6.toInt(), 0xFF6B4FD8.toInt(), android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, size.toFloat(), size.toFloat(), p)
        p.shader = null; p.color = 0xFFF3ECE6.toInt()
        c.drawCircle(size / 2f, size * 0.40f, size * 0.17f, p)
        c.drawOval(android.graphics.RectF(size * 0.18f, size * 0.64f, size * 0.82f, size * 1.15f), p)
        val f = java.io.File(Graph.context.filesDir, "avatars/test.jpg").apply { parentFile?.mkdirs() }
        f.outputStream().use { bmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, 90, it) }
        return f.absolutePath
    }

    @Test
    fun intro() {
        val app = Graph.app
        app.showIntro = true
        rule.mainClock.autoAdvance = false
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        var last = 0L
        val keys = listOf(250L, 560L, 820L, 1120L, 1380L, 1620L, 1900L, 2300L)
        // Every 40 ms for the animated preview, plus the key frames.
        val times = ((0L..2720L step 40L).toList() + keys).distinct().sorted()
        java.io.File(out + "intro").mkdirs()
        times.forEach { t ->
            rule.mainClock.advanceTimeBy(t - last)
            last = t
            val k = keys.indexOf(t)
            if (k >= 0) rule.onRoot().captureRoboImage(out + "00-intro-${k + 1}.png")
            if (t % 40L == 0L) rule.onRoot().captureRoboImage(out + "intro/f%05d.png".format(t))
        }
    }

    @Test
    fun screens() {
        val app = Graph.app
        app.showIntro = false
        rule.setContent { WatchXTheme { WatchXRoot(app) } }
        shot("01-onboarding", 2500)

        rule.runOnUiThread {
            Graph.store.create("Ana")
            OPEN_MOVIES.take(2).forEach { Graph.store.favorite(it) }
            Graph.store.progress(Selection(OPEN_MOVIES[2], com.watchx.app.core.jsonOf("url" to OPEN_MOVIES[2].directUrl), OPEN_MOVIES[2].id), 240_000, 734_000)
        }
        shot("02-home", 6000)
        rule.runOnUiThread { app.goTab(Tab.Explore) }
        shot("03-explore", 5000)
        rule.runOnUiThread { app.openDetails(OPEN_MOVIES[0], null) }
        shot("04-details", 3000)
        rule.runOnUiThread { app.navigate(Route.Details(Meta(id = "tt0903747", type = "series", name = "Breaking Bad"))) }
        shot("05-details-series", 6000)
        rule.runOnUiThread { app.goTab(Tab.Rooms) }
        shot("06-rooms", 2500)
        rule.runOnUiThread { app.goTab(Tab.Library) }
        shot("07-library", 2000)
        rule.runOnUiThread { app.goTab(Tab.Youtube) }
        shot("08-youtube", 2500)
        rule.runOnUiThread { Graph.store.setPhoto(null, fakePhoto()) }
        rule.runOnUiThread { app.navigate(Route.Settings) }
        shot("09-settings", 2000)
        rule.runOnUiThread { app.navigate(Route.Addons) }
        shot("10-addons", 2000)
        rule.runOnUiThread { app.navigate(Route.Profiles) }
        shot("11-profiles", 2000)
        rule.runOnUiThread { app.createRoom("Noite do filme", false) }
        shot("12-room-live", 4000)
        rule.runOnUiThread { app.room.sendChat("Bora começar?"); app.room.createPoll("O que vamos ver?", listOf("Sintel", "Tears of Steel")) }
        shot("13-room-chat", 2500)
        rule.runOnUiThread { app.play(Selection(OPEN_MOVIES[1], com.watchx.app.core.jsonOf("url" to OPEN_MOVIES[1].directUrl), OPEN_MOVIES[1].id), 0, OPEN_MOVIES[1]) }
        shot("14-player-room", 4000)
    }
}
