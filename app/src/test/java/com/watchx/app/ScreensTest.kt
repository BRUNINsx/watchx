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

    @Test
    fun screens() {
        val app = Graph.app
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
