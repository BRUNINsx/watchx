package com.watchx.app

import android.content.Context
import com.watchx.app.core.RoomDraft
import com.watchx.app.core.Store
import com.watchx.app.core.Stremio
import com.watchx.app.room.Room
import com.watchx.app.room.RoomProfile
import com.watchx.app.call.CallManager
import com.watchx.app.cast.CastManager
import com.watchx.app.player.PlayerController
import com.watchx.app.torrent.TorrentEngine
import com.watchx.app.ui.AppState
import com.watchx.app.ui.ToastKind
import kotlinx.coroutines.launch
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import okhttp3.Cache
import okhttp3.OkHttpClient
import java.io.File
import java.util.concurrent.TimeUnit

/** Tiny service locator: one instance of each long-lived component for the whole process. */
object Graph {
    lateinit var context: Context; private set
    lateinit var http: OkHttpClient; private set
    lateinit var store: Store; private set
    lateinit var stremio: Stremio; private set
    lateinit var room: Room; private set
    lateinit var player: PlayerController; private set
    lateinit var call: CallManager; private set
    lateinit var app: AppState; private set
    lateinit var cast: CastManager; private set
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    val torrent: TorrentEngine by lazy { TorrentEngine(context) }
    val torrentStarted get() = torrentInit
    private var torrentInit = false

    fun init(ctx: Context) {
        context = ctx.applicationContext
        http = OkHttpClient.Builder()
            .cache(Cache(File(ctx.cacheDir, "http"), 64L * 1024 * 1024))
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(25, TimeUnit.SECONDS)
            .pingInterval(0, TimeUnit.SECONDS)
            .addInterceptor { chain ->
                val req = chain.request()
                chain.proceed(
                    if (req.header("User-Agent") == null) req.newBuilder().header("User-Agent", "WatchX-Android/" + BuildConfig.VERSION_NAME).build() else req
                )
            }
            .build()
        store = Store(File(ctx.filesDir, "watchx.json"))
        stremio = Stremio(http)
        room = Room(http).apply { profile = StoreRoomProfile(store) }
        player = PlayerController(context, http, { torrentInit = true; torrent }, scope)
        call = CallManager(context, room, { store.profile?.settings ?: com.watchx.app.core.Settings() }) { msg ->
            scope.launch { app.toast(msg, ToastKind.Error) }
        }
        app = AppState(player, call)
        cast = CastManager(context, http, player, { torrentInit = true; torrent }, scope, { store.profile?.settings ?: com.watchx.app.core.Settings() }) { msg, error ->
            scope.launch { app.toast(msg, if (error) ToastKind.Error else ToastKind.Success) }
        }
        player.onMediaResolved = { cast.push() }
        player.onStopped = { cast.disconnect(resume = false) }
        cast.onAdopt = { t, tag -> app.adoptCast(t, tag) }
    }
}

class StoreRoomProfile(private val store: Store) : RoomProfile {
    override val name get() = store.profile?.name ?: "Convidado"
    override val broker get() = store.profile?.settings?.broker?.takeIf { it.startsWith("wss://") } ?: com.watchx.app.core.DEFAULT_BROKER
    override val publicKey get() = store.profile?.publicKey
    override val privateKey get() = store.profile?.privateKey
    override val draft get() = store.profile?.roomDraft
    override fun saveKeys(publicKey: String, privateKey: String) = store.setKeys(publicKey, privateKey)
    override fun saveRoomInfo(invite: String, name: String) = store.setRoomInfo(invite, name)
    override fun saveDraft(draft: RoomDraft?) = store.setRoomDraft(draft)
}
