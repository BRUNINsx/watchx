package com.watchx.app.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.watchx.app.Graph
import com.watchx.app.call.CallManager
import com.watchx.app.core.CINEMETA
import com.watchx.app.core.CatalogDef
import com.watchx.app.core.Meta
import com.watchx.app.core.Profile
import com.watchx.app.core.Selection
import com.watchx.app.core.StreamInfo
import com.watchx.app.core.Video
import com.watchx.app.player.PlayerController
import com.watchx.app.room.RoomState
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

sealed interface Route {
    data object Main : Route
    data class Details(val meta: Meta, val sharedKey: String? = null) : Route
    data object Player : Route
    data object Settings : Route
    data object Addons : Route
    data object Profiles : Route
}

enum class Tab(val icon: String, val label: String) {
    Home("home", "Início"),
    Explore("film", "Cinema"),
    Youtube("youtube", "YouTube"),
    Rooms("users", "Salas"),
    Library("heart", "Minha lista"),
}

enum class ToastKind { Info, Success, Error }

data class Toast(val text: String, val kind: ToastKind = ToastKind.Info, val id: Long = System.nanoTime())

data class HomeRow(val id: String, val eyebrow: String, val title: String, val items: List<Meta>, val loading: Boolean = false, val error: String? = null, val catalog: CatalogDef? = null)

/** Open movies that always play (Blender Foundation, HTTPS). */
val OPEN_MOVIES = listOf(
    Meta(
        id = "wx:bigbuckbunny", type = "movie", name = "Big Buck Bunny", releaseInfo = "2008", imdbRating = "6.4",
        genres = listOf("Animação", "Comédia"),
        poster = "https://images.metahub.space/poster/medium/tt1254207/img",
        background = "https://images.metahub.space/background/medium/tt1254207/img",
        description = "Um coelho tranquilo, três pequenos encrenqueiros e uma grande ideia. Curta de animação da Blender Foundation, disponível para assistir agora.",
        directUrl = "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
    ),
    Meta(
        id = "wx:sintel", type = "movie", name = "Sintel · Trailer", releaseInfo = "2010", imdbRating = "7.4",
        genres = listOf("Fantasia", "Animação"),
        poster = "https://images.metahub.space/poster/medium/tt1727587/img",
        background = "https://images.metahub.space/background/medium/tt1727587/img",
        description = "Uma jovem embarca em uma jornada para encontrar seu pequeno dragão. Trailer oficial do projeto aberto da Blender Foundation.",
        directUrl = "https://media.w3.org/2010/05/sintel/trailer.mp4",
    ),
    Meta(
        id = "wx:tearsofsteel", type = "movie", name = "Tears of Steel", releaseInfo = "2012", imdbRating = "5.4",
        genres = listOf("Ficção científica", "Ação"),
        poster = "https://images.metahub.space/poster/medium/tt2285752/img",
        background = "https://images.metahub.space/background/medium/tt2285752/img",
        description = "Uma equipe tenta salvar o mundo em uma Amsterdã futurista. Curta aberto da Blender Foundation.",
        directUrl = "https://demo.unified-streaming.com/k8s/features/stable/video/tears-of-steel/tears-of-steel.ism/.m3u8",
    ),
)

val OPEN_YOUTUBE = listOf(
    Selection.youtube("aqz-KE-bpKQ", "Big Buck Bunny · Blender"),
    Selection.youtube("eRsGyueVLvQ", "Sintel · Blender"),
    Selection.youtube("R6MlUcmOul8", "Tears of Steel · Blender"),
)

/** UI controller: navigation, toasts, home catalogs and the glue between player, room and call. */
class AppState(val player: PlayerController, val call: CallManager) {
    val store = Graph.store
    val stremio = Graph.stremio
    val room = Graph.room
    private val scope = Graph.scope
    private val aniSkip = com.watchx.app.core.AniSkip(Graph.http)

    var stack by mutableStateOf(listOf<Route>(Route.Main)); private set
    var tab by mutableStateOf(Tab.Home)
    var pipMode by mutableStateOf(false)
    /** Opening animation, once per app start. */
    var showIntro by mutableStateOf(true)
    var pendingInvite by mutableStateOf<String?>(null)
    var roomSheet by mutableStateOf<String?>(null)

    private val _toast = MutableStateFlow<Toast?>(null)
    val toast: StateFlow<Toast?> = _toast.asStateFlow()
    private var toastJob: Job? = null

    val homeRows = mutableStateListOf<HomeRow>()
    var hero by mutableStateOf<List<Meta>>(emptyList()); private set
    private var homeKey = ""

    val explore by lazy { com.watchx.app.ui.screens.ExploreModel(this) }
    val youtube by lazy { com.watchx.app.ui.screens.YoutubeModel(this) }

    /** Test hook: when set, source sheets show this instead of asking the addons. */
    @androidx.annotation.VisibleForTesting
    var debugStreams: com.watchx.app.core.StreamResult? = null

    val route get() = stack.last()
    val profile: Profile? get() = store.profile

    init {
        player.onProgress = { sel, pos, dur -> store.progress(sel, pos, dur, done = player.inCredits(pos, dur)) }
        player.onUserChange = { if (room.state.value.isHost) room.playbackChanged() }
        player.onEnded = { onEnded() }
        player.onNotice = { msg -> scope.launch { toast(msg) } }
        player.introMark = { sel -> profile?.intros?.get(sel.media.key) }
        player.onIntroLearned = { sel, mark -> store.setIntro(sel.media.key, mark) }
        player.hasNextEpisode = { nextEpisode() != null }
        player.onSkipToNext = { playNextEpisode() }
        player.onNeedSkips = { sel, dur ->
            scope.launch {
                val segs = runCatching { aniSkip.segments(player.ui.value.meta ?: sel.media, sel.videoId, dur) }.getOrDefault(emptyList())
                if (segs.isNotEmpty()) player.setSkips(sel, segs)
            }
        }
        room.localPlayback = { sel ->
            val cur = player.ui.value.selection
            if (sel != null && cur != null && sel.key == cur.key) player.positionNow() to player.isPlayingNow() else null
        }
        room.onPlayback = { sel, pos, playing, changed ->
            scope.launch {
                val following = !room.state.value.isHost
                val current = player.ui.value.selection
                if (sel == null) {
                    if (current != null && following) player.stop()
                } else if (changed || current?.key != sel.key) {
                    val s = store.profile?.settings ?: com.watchx.app.core.Settings()
                    player.load(sel, pos, playing, s, following = following, inRoom = true)
                    if (route != Route.Player) navigate(Route.Player)
                } else if (following) player.syncTo(pos, playing)
            }
        }
        // Whatever started the player (Continuar assistindo, a room, the TV), fetch the episode list so
        // "Próximo episódio" and the openings work.
        scope.launch {
            player.ui.map { u -> Triple(u.selection?.media?.key, u.selection?.videoId, u.meta?.videos?.isNotEmpty() == true) }
                .distinctUntilChanged()
                .collect { ensureEpisodes() }
        }
        room.onSignal = { from, data -> call.onSignal(from, data) }
        room.onPeerLeft = { call.onPeerLeft(it) }
        room.onError = { msg -> scope.launch { toast(msg, ToastKind.Error) } }
        room.onChat = { m ->
            scope.launch { if (route != Route.Player && tab != Tab.Rooms && !m.system) toast("${m.name}: ${m.text}") }
        }
        scope.launch {
            var lastActive = false
            room.state.collect { s ->
                call.onRoomState(s)
                player.setFollowing(s.active && !s.isHost && player.ui.value.selection != null)
                if (lastActive && !s.active) call.leave()
                lastActive = s.active
            }
        }
    }

    // ---- navigation --------------------------------------------------------------------

    fun navigate(r: Route) {
        stack = if (r == Route.Player) stack.filter { it != Route.Player } + r else stack + r
    }

    fun back(): Boolean {
        if (stack.size <= 1) {
            if (tab != Tab.Home) { tab = Tab.Home; return true }
            return false
        }
        val leaving = stack.last()
        stack = stack.dropLast(1)
        if (leaving == Route.Player && !room.state.value.active) player.stop()
        return true
    }

    fun goTab(t: Tab) {
        stack = listOf(Route.Main)
        tab = t
    }

    fun toast(text: String, kind: ToastKind = ToastKind.Info) {
        _toast.value = Toast(text, kind)
        toastJob?.cancel()
        toastJob = scope.launch { delay(if (kind == ToastKind.Error) 5200 else 3400); _toast.value = null }
    }

    fun dismissToast() { _toast.value = null }

    // ---- playback ----------------------------------------------------------------------

    fun openDetails(m: Meta, sharedKey: String? = null) {
        if (m.isYoutube) { play(Selection.youtube(m.id, m.name)); return }
        navigate(Route.Details(m, sharedKey))
    }

    fun resumeFor(sel: Selection): Long =
        profile?.history?.firstOrNull { h ->
            val s = h.parsed
            s != null && s.videoId == sel.videoId && s.media.type == sel.media.type && !h.finished
        }?.position?.toLong() ?: 0L

    /** Start (solo), choose (host) or suggest (guest). */
    fun play(sel: Selection, start: Long? = null, meta: Meta? = null) {
        val rs = room.state.value
        val cur = player.ui.value
        // Already on the TV (e.g. picked back up after the app was closed): just open the controls.
        if (!rs.active && player.remote != null && cur.castReady && cur.selection?.key == sel.key && start == null) {
            if (meta != null && meta.videos.isNotEmpty()) player.setMeta(sel, meta)
            navigate(Route.Player)
            return
        }
        val pos = start ?: resumeFor(sel)
        if (rs.active) {
            if (rs.isHost) {
                room.choose(sel, pos)
                navigate(Route.Player)
            } else {
                room.suggest(sel)
                toast("Sugestão enviada para a fila.", ToastKind.Success)
            }
            return
        }
        val s = profile?.settings ?: com.watchx.app.core.Settings()
        player.load(sel, pos, true, s, meta = meta)
        navigate(Route.Player)
    }

    /**
     * Swap the source of what is playing and continue from the same point. In a room only the host can, and the
     * new source goes to everyone.
     */
    fun switchSource(sel: Selection, meta: Meta?) {
        val rs = room.state.value
        if (rs.active && !rs.isHost) { toast("Só o anfitrião troca a fonte da sala."); return }
        val cur = player.ui.value
        val here = player.positionNow()
        val pos = if (here > 1000 && cur.selection?.videoId == sel.videoId) here else resumeFor(sel)
        if (rs.active) {
            room.choose(sel, pos)
            toast("Fonte trocada para toda a sala.", ToastKind.Success)
            return
        }
        val s = profile?.settings ?: com.watchx.app.core.Settings()
        player.load(sel, pos, true, s, meta = meta ?: cur.meta)
        if (route != Route.Player) navigate(Route.Player)
        toast("Trocando de fonte…")
    }

    /** A TV that kept playing after the app closed was found again. */
    fun adoptCast(t: com.watchx.app.cast.RemoteTarget, tag: String?) {
        val sel = tag?.let { findTagged(it) }
        if (sel != null && !room.state.value.active && player.ui.value.selection == null) {
            player.adoptRemote(t, sel, profile?.settings ?: com.watchx.app.core.Settings())
            toast("Conectado à ${t.name}: ${sel.media.name}", ToastKind.Success)
            return
        }
        player.beginRemote(t)
        if (player.ui.value.selection != null) Graph.cast.push()
        toast("Conectado à ${t.name}.", ToastKind.Success)
    }

    private fun findTagged(tag: String): Selection? {
        val o = runCatching { org.json.JSONObject(tag) }.getOrNull() ?: return null
        val hist = profile?.history ?: return null
        return hist.firstNotNullOfOrNull { h -> h.parsed?.takeIf { it.key == o.optString("k") } }
            ?: hist.firstNotNullOfOrNull { h -> h.parsed?.takeIf { it.videoId == o.optString("v") && it.media.key == o.optString("m") } }
    }

    /** Ask the subtitle addons (and OpenSubtitles) for more subtitles for what is playing. */
    fun findSubtitles() {
        val ui = player.ui.value
        val sel = ui.selection ?: return
        val p = profile ?: return
        if (ui.subsSearching || sel.media.isYoutube) return
        player.setSubsSearching()
        scope.launch {
            val found = runCatching { stremio.subtitles(ui.meta ?: sel.media, sel.videoId, p.addons) }.getOrDefault(emptyList())
            if (player.ui.value.selection?.key == sel.key) player.addSubtitleOptions(found.mapNotNull { com.watchx.app.core.SubtitleInfo.from(it) })
        }
    }

    /** Open a room (if needed) with this selection already on screen. */
    fun playTogether(sel: Selection) {
        val rs = room.state.value
        if (rs.active) { play(sel); return }
        val pos = resumeFor(sel)
        room.create("Sessão de " + sel.media.name.take(40)) {
            scope.launch {
                room.choose(sel, pos)
                navigate(Route.Player)
                toast("Sala criada. Toque em convidar para chamar a turma.", ToastKind.Success)
            }
        }
    }

    fun playDirect(url: String, title: String) = runCatching {
        val u = java.net.URI(url.trim())
        require(u.scheme == "http" || u.scheme == "https" || u.scheme == "content" || u.scheme == "file")
        play(Selection.direct(url.trim(), title))
    }.onFailure { toast("Use um link HTTP ou HTTPS para vídeo MP4, MKV ou HLS.", ToastKind.Error) }

    // ---- next episode ------------------------------------------------------------------

    private val metaCache = HashMap<String, Meta>()
    private val metaLoading = HashSet<String>()

    /** Full meta (with the episode list) for what is playing, when it came without one. */
    private fun ensureEpisodes() {
        val u = player.ui.value
        val sel = u.selection ?: return
        val m = sel.media
        if (u.meta?.videos?.isNotEmpty() == true || m.isYoutube || m.directUrl.isNotEmpty()) return
        if (!(m.isSeries || m.type == "anime" || sel.videoId != m.id)) return
        metaCache[m.key]?.let { player.setMeta(sel, it); return }
        val p = profile ?: return
        if (!metaLoading.add(m.key)) return
        scope.launch {
            val full = runCatching { stremio.meta(u.meta ?: m, p.addons) }.getOrNull()
            metaLoading.remove(m.key)
            if (full != null && full.videos.isNotEmpty()) {
                metaCache[m.key] = full
                player.setMeta(sel, full)
            }
        }
    }

    fun nextEpisode(): Video? {
        val ui = player.ui.value
        val sel = ui.selection ?: return null
        val meta = ui.meta ?: return null
        if (meta.videos.size < 2) return null
        val numbered = meta.videos.filter { it.season > 0 }.ifEmpty { meta.videos }
        val eps = numbered.sortedWith(compareBy({ it.season }, { it.episode }))
        val i = eps.indexOfFirst { it.id == sel.videoId || (it.season > 0 && sel.videoId.endsWith(":${it.season}:${it.episode}")) }
        return if (i >= 0) eps.getOrNull(i + 1) else null
    }

    private var autoNextJob: Job? = null

    fun playNextEpisode() {
        val ui = player.ui.value
        val sel = ui.selection ?: return
        val meta = ui.meta ?: return
        val next = nextEpisode() ?: return
        val p = profile ?: return
        if (room.state.value.active && !room.state.value.isHost) return
        // Moving on from the credits (or past half of it): the episode leaves Continuar assistindo.
        player.saveProgress()
        val pos = player.positionNow()
        val dur = player.durationNow()
        if (dur <= 0 || pos >= dur / 2) store.markDone(sel)
        autoNextJob?.cancel()
        autoNextJob = scope.launch {
            toast("Buscando ${next.label}…")
            val res = runCatching { stremio.streams(meta, next.id, p.addons) }.getOrNull()
            val prev = sel.stream
            val pick = res?.sources?.map { StreamInfo(it) }?.filter { it.playable }?.let { list ->
                list.firstOrNull { it.bingeGroup != null && it.bingeGroup == prev.bingeGroup }
                    ?: list.firstOrNull { it.addonUrl == prev.addonUrl && it.quality == prev.quality }
                    ?: list.firstOrNull { it.addonUrl == prev.addonUrl }
            }
            if (pick == null) {
                toast("Escolha uma fonte para ${next.label}.")
                navigate(Route.Details(meta.copy(), null))
                return@launch
            }
            val src = com.watchx.app.core.withSubtitles(pick.raw, res.subtitles)
            val newSel = Selection(meta, src, stremio.streamVideoId(meta, next.id, pick.raw))
            play(newSel, 0, meta)
        }
    }

    private fun onEnded() {
        val s = profile?.settings ?: return
        if (s.autoplayNext && nextEpisode() != null && (!room.state.value.active || room.state.value.isHost)) playNextEpisode()
    }

    // ---- home --------------------------------------------------------------------------

    fun loadHome(force: Boolean = false) {
        val p = profile ?: return
        val key = p.id + "|" + p.addons.joinToString { it.url }
        if (!force && key == homeKey && homeRows.isNotEmpty()) return
        homeKey = key
        homeRows.clear()
        homeRows += HomeRow("open", "SEM ESPERA", "Prontos para o play", OPEN_MOVIES)
        homeRows += HomeRow("movies", "CINEMA", "O que está em alta", emptyList(), loading = true)
        homeRows += HomeRow("series", "SÉRIES", "Só mais um episódio", emptyList(), loading = true)
        val extra = p.addons.filter { it.url != CINEMETA }.flatMap { a ->
            a.catalogs.filter { !it.needsExtra && (it.type == "movie" || it.type == "series" || it.type == "anime" || it.type == "tv") }
        }.take(10)
        extra.forEach { c -> homeRows += HomeRow(c.key, c.addonName.uppercase(), c.name.ifBlank { "Catálogo" }, emptyList(), loading = true, catalog = c) }
        fun set(id: String, items: List<Meta>?, err: String?) {
            val i = homeRows.indexOfFirst { it.id == id }
            if (i >= 0) homeRows[i] = homeRows[i].copy(items = items ?: emptyList(), loading = false, error = err)
        }
        scope.launch {
            runCatching { stremio.catalog("movie") }
                .onSuccess { list -> set("movies", list, null); hero = list.filter { it.background.isNotEmpty() }.take(7) }
                .onFailure { set("movies", null, it.message); if (hero.isEmpty()) hero = OPEN_MOVIES }
        }
        scope.launch {
            runCatching { stremio.catalog("series") }.onSuccess { set("series", it, null) }.onFailure { set("series", null, it.message) }
        }
        extra.forEach { c ->
            scope.launch {
                runCatching { stremio.catalog(c.type, addon = c.addonUrl, id = c.id) }
                    .onSuccess { set(c.key, it, null) }.onFailure { set(c.key, null, it.message) }
            }
        }
    }

    // ---- rooms -------------------------------------------------------------------------

    fun createRoom(name: String, withCurrent: Boolean) {
        val cur = player.ui.value.selection
        val pos = player.positionNow()
        room.create(name) {
            scope.launch {
                goTab(Tab.Rooms)
                toast("Sala criada. Envie o convite para a turma.", ToastKind.Success)
                if (withCurrent && cur != null) { room.choose(cur, pos); navigate(Route.Player) }
            }
        }
    }

    fun joinRoom(code: String) {
        if (player.ui.value.selection != null) player.stop()
        room.join(code) { scope.launch { goTab(Tab.Rooms); toast("Você entrou na sala.", ToastKind.Success) } }
    }

    fun leaveRoom() {
        call.leave()
        room.leave()
        if (stack.contains(Route.Player)) { stack = stack.filter { it != Route.Player } }
        player.stop()
        toast("Você saiu da sala.")
    }

    val roomState: StateFlow<RoomState> get() = room.state
}
