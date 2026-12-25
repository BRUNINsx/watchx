package com.watchx.app

import android.Manifest
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.util.Rational
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.watchx.app.core.Selection
import com.watchx.app.player.PlayMode
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tab
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WatchXRoot
import com.watchx.app.ui.screens.youtubeId
import com.watchx.app.ui.theme.WatchXTheme
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    private val app get() = Graph.app
    private var askedNotifications = false

    private val notifPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { }

    private val pipReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.getStringExtra("cmd")) {
                "toggle" -> if (app.player.ui.value.following) app.toast("Só o anfitrião controla o play.") else app.player.toggle()
                "back" -> if (!app.player.ui.value.following) app.player.seekBy(-10_000)
                "fwd" -> if (!app.player.ui.value.following) app.player.seekBy(10_000)
            }
            updatePip()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        super.onCreate(savedInstanceState)
        setContent { WatchXTheme { WatchXRoot(app) } }
        ContextCompat.registerReceiver(this, pipReceiver, IntentFilter(PIP_ACTION), ContextCompat.RECEIVER_NOT_EXPORTED)
        if (savedInstanceState == null) handleIntent(intent)
        // Pick the TV back up if it kept playing while the app was closed.
        runCatching { Graph.cast.warmUp() }

        lifecycleScope.launch {
            repeatOnLifecycle(Lifecycle.State.STARTED) {
                launch {
                    app.roomState.map { it.active }.distinctUntilChanged().collect { active ->
                        if (active) {
                            RoomService.start(this@MainActivity)
                            askNotifications()
                        }
                    }
                }
                launch {
                    combine(app.player.ui, app.roomState) { u, _ -> Triple(u.playing, u.aspect, u.mode) }.distinctUntilChanged().collect { updatePip() }
                }
            }
        }
    }

    override fun onDestroy() {
        runCatching { unregisterReceiver(pipReceiver) }
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun askNotifications() {
        if (askedNotifications || Build.VERSION.SDK_INT < 33) return
        askedNotifications = true
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            notifPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
    }

    // ---- Links ---------------------------------------------------------------------------

    private fun handleIntent(intent: Intent?) {
        intent ?: return
        val data = intent.data
        when {
            intent.action == Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT)?.let { handleText(it) }
            data == null -> Unit
            data.scheme == "watchx" -> {
                val code = (data.host?.takeIf { it != "join" } ?: "") + (data.path ?: "").removePrefix("/")
                if (code.isNotBlank()) join(code.removePrefix("join/"))
            }
            data.scheme == "stremio" -> installAddon(data.toString())
            data.host == "watchx.bnzeraz.chatgpt.site" || (data.host == "bruninsx.github.io" && (data.path ?: "").startsWith("/watchx")) -> {
                val frag = data.fragment ?: ""
                if (frag.startsWith("join=")) join(data.toString()) else app.goTab(Tab.Home)
            }
            data.scheme == "http" || data.scheme == "https" || data.scheme == "content" || data.scheme == "file" -> {
                if (app.profile == null) return
                app.playDirect(data.toString(), displayName(data))
            }
        }
    }

    private fun handleText(text: String) {
        if (app.profile == null) return
        val t = text.trim()
        val link = Regex("https?://\\S+").find(t)?.value ?: t
        when {
            link.contains("#join=") || link.startsWith("watchx://") -> join(link)
            youtubeId(link) != null && (link.contains("youtu") || link.length == 11) -> app.play(Selection.youtube(youtubeId(link)!!, "Vídeo do YouTube"), 0)
            link.endsWith("manifest.json") || link.startsWith("stremio://") -> installAddon(link)
            link.startsWith("http") -> app.playDirect(link, "Vídeo compartilhado")
            else -> app.toast("Não entendi esse link.", ToastKind.Error)
        }
    }

    private fun join(code: String) {
        if (app.profile == null) { app.pendingInvite = code; return }
        val rs = app.roomState.value
        if (rs.active && (code.contains(rs.invite) && rs.invite.isNotEmpty())) { app.goTab(Tab.Rooms); return }
        app.pendingInvite = code
        app.joinRoom(code)
    }

    private fun installAddon(url: String) {
        if (app.profile == null) return
        Graph.scope.launch {
            runCatching { app.stremio.install(url) }
                .onSuccess { app.store.addAddon(it); app.toast("${it.name} instalado.", ToastKind.Success); app.loadHome(force = true) }
                .onFailure { app.toast(it.message ?: "Não foi possível instalar o complemento.", ToastKind.Error) }
            app.navigate(Route.Addons)
        }
    }

    private fun displayName(uri: Uri): String {
        if (uri.scheme == "content") {
            runCatching {
                contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                    if (c.moveToFirst()) return c.getString(0).substringBeforeLast('.')
                }
            }
        }
        return uri.lastPathSegment?.substringBeforeLast('.')?.takeIf { it.isNotBlank() } ?: "Meu vídeo"
    }

    // ---- Picture in picture -----------------------------------------------------------------

    private fun pipSupported() = Build.VERSION.SDK_INT >= 26 && packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun shouldPip(): Boolean {
        val u = app.player.ui.value
        return app.route == Route.Player && u.mode != PlayMode.None && u.casting == null && (u.playing || app.roomState.value.active)
    }

    private fun pipParams(): PictureInPictureParams? {
        if (!pipSupported()) return null
        val u = app.player.ui.value
        val a = u.aspect.takeIf { it.isFinite() && it > 0 } ?: (16f / 9f)
        val ratio = Rational((a.coerceIn(0.42f, 2.38f) * 1000).toInt(), 1000)
        fun act(cmd: String, icon: Int, title: String, req: Int) = RemoteAction(
            Icon.createWithResource(this, icon), title, title,
            PendingIntent.getBroadcast(this, req, Intent(PIP_ACTION).setPackage(packageName).putExtra("cmd", cmd), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
        )
        val actions = if (u.mode == PlayMode.Exo || u.mode == PlayMode.Youtube) listOf(
            act("back", android.R.drawable.ic_media_rew, "Voltar 10s", 1),
            act("toggle", if (u.playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play, if (u.playing) "Pausar" else "Tocar", 2),
            act("fwd", android.R.drawable.ic_media_ff, "Avançar 10s", 3),
        ) else emptyList()
        val b = PictureInPictureParams.Builder().setAspectRatio(ratio).setActions(actions)
        if (Build.VERSION.SDK_INT >= 31) b.setAutoEnterEnabled(shouldPip()).setSeamlessResizeEnabled(true)
        return b.build()
    }

    private fun updatePip() {
        if (!pipSupported()) return
        runCatching { pipParams()?.let { setPictureInPictureParams(it) } }
    }

    fun enterPip() {
        if (!pipSupported()) { app.toast("Seu aparelho não suporta janela flutuante.", ToastKind.Error); return }
        runCatching { pipParams()?.let { enterPictureInPictureMode(it) } }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (Build.VERSION.SDK_INT in 26..30 && shouldPip()) enterPip()
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        app.pipMode = isInPictureInPictureMode
    }

    override fun onStop() {
        super.onStop()
        // PiP window dismissed: stop solo playback quietly.
        // Casting keeps going with the screen off.
        val casting = app.player.remote != null
        if (app.pipMode && !app.roomState.value.active && !casting) app.player.pause()
        if (!app.roomState.value.active && app.route == Route.Player && !app.pipMode && !isChangingConfigurations && !casting) app.player.pause()
        app.player.saveProgress()
    }

    companion object {
        private const val PIP_ACTION = "com.watchx.app.PIP"
    }
}
