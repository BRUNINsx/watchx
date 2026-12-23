package com.watchx.app.core

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.encodeToJsonElement
import java.io.File
import java.security.SecureRandom

fun randomId(): String {
    val b = ByteArray(16).also { SecureRandom().nextBytes(it) }
    return "wx-" + b.joinToString("") { "%02x".format(it) }
}

/** Profiles, history, favorites and addons. Persisted as one JSON file, like the web localStorage. */
class Store(private val file: File) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val saves = Channel<AppData>(Channel.CONFLATED)
    private val _data = MutableStateFlow(load())
    val data: StateFlow<AppData> = _data.asStateFlow()

    val profile: Profile? get() = _data.value.let { d -> d.profiles.firstOrNull { it.id == d.activeId } }

    init {
        scope.launch {
            for (d in saves) runCatching {
                val tmp = File(file.parentFile, file.name + ".tmp")
                tmp.writeText(WxJson.encodeToString(AppData.serializer(), d))
                if (!tmp.renameTo(file)) { file.delete(); tmp.renameTo(file) }
            }
        }
    }

    private fun load(): AppData = runCatching {
        if (file.exists()) WxJson.decodeFromString(AppData.serializer(), file.readText()) else AppData()
    }.getOrDefault(AppData())

    private fun commit(transform: (AppData) -> AppData) {
        _data.update(transform)
        saves.trySend(_data.value)
    }

    fun updateProfile(id: String? = null, transform: (Profile) -> Profile) = commit { d ->
        val target = id ?: d.activeId
        d.copy(profiles = d.profiles.map { if (it.id == target) transform(it) else it })
    }

    fun create(name: String): Profile {
        val n = _data.value.profiles.size
        val p = Profile(
            id = randomId(),
            name = name.trim().take(30).ifEmpty { "Convidado" },
            color = PROFILE_COLORS[n % PROFILE_COLORS.size],
        )
        commit { it.copy(activeId = p.id, profiles = it.profiles + p) }
        return p
    }

    fun select(id: String) = commit { d -> if (d.profiles.any { it.id == id }) d.copy(activeId = id) else d }

    fun setPhoto(id: String?, path: String?) {
        val target = id ?: _data.value.activeId
        val old = _data.value.profiles.firstOrNull { it.id == target }?.photo
        updateProfile(target) { it.copy(photo = path) }
        if (old != null && old != path) runCatching { File(old).delete() }
    }

    fun deleteProfile(id: String) = commit { d ->
        d.profiles.firstOrNull { it.id == id }?.photo?.let { runCatching { File(it).delete() } }
        val rest = d.profiles.filter { it.id != id }
        d.copy(profiles = rest, activeId = if (d.activeId == id) rest.firstOrNull()?.id ?: "" else d.activeId)
    }

    fun rename(name: String) = updateProfile { it.copy(name = name.trim().take(30).ifEmpty { "Convidado" }) }
    fun setColor(color: String) = updateProfile { it.copy(color = color) }
    fun settings(transform: (Settings) -> Settings) = updateProfile { it.copy(settings = transform(it.settings)) }

    fun progress(sel: Selection, position: Long, duration: Long, profileId: String? = null, done: Boolean = false) {
        if (position < 1000) return
        updateProfile(profileId) { p ->
            val same = { h: HistoryEntry -> h.parsed.let { s -> s != null && s.videoId == sel.videoId && s.media.type == sel.media.type } }
            val prev = p.history.firstOrNull(same)
            val rest = p.history.filterNot(same)
            val entry = HistoryEntry(
                selection = sel.toWebJson(),
                position = position.toDouble(),
                duration = duration.coerceAtLeast(0).toDouble(),
                at = System.currentTimeMillis(),
                // Still in the credits after it was marked watched: stays watched; started over: not anymore.
                done = done || (prev?.done == true && position >= prev.position - 30_000),
            )
            p.copy(history = (listOf(entry) + rest).take(60))
        }
    }

    fun favorite(m: Meta) = updateProfile { p ->
        val was = p.isFavorite(m)
        val rest = p.favorites.filter { !(it.id == m.id && it.type == m.type) }
        p.copy(favorites = if (was) rest else listOf(m.copy(videos = emptyList())) + rest)
    }

    /** The next episode was started from this one: it no longer shows in Continuar assistindo. */
    fun markDone(sel: Selection) = updateProfile { p ->
        p.copy(history = p.history.map { h ->
            val s = h.parsed
            if (s != null && s.videoId == sel.videoId && s.media.type == sel.media.type) h.copy(done = true) else h
        })
    }

    fun removeHistory(videoId: String) = updateProfile { p ->
        p.copy(history = p.history.filter { it.parsed?.videoId != videoId })
    }

    fun clearHistory() = updateProfile { it.copy(history = emptyList()) }

    fun addAddon(a: AddonEntry) = updateProfile { p ->
        if (p.addons.any { it.url == a.url }) p.copy(addons = p.addons.map { if (it.url == a.url) a else it })
        else p.copy(addons = p.addons + a)
    }

    fun removeAddon(url: String) = updateProfile { p -> p.copy(addons = p.addons.filter { it.url != url }) }

    fun moveAddon(url: String, delta: Int) = updateProfile { p ->
        val list = p.addons.toMutableList()
        val i = list.indexOfFirst { it.url == url }
        val j = (i + delta).coerceIn(0, list.lastIndex)
        if (i >= 0 && i != j) { val x = list.removeAt(i); list.add(j, x) }
        p.copy(addons = list)
    }

    fun setKeys(publicKey: String, privateKey: String) =
        updateProfile { it.copy(publicKey = publicKey, privateKey = privateKey) }

    fun setRoomInfo(invite: String?, name: String?) =
        updateProfile { it.copy(lastInvite = invite ?: it.lastInvite, lastRoomName = name ?: it.lastRoomName) }

    fun setIntro(seriesKey: String, mark: IntroMark?) = updateProfile { p ->
        p.copy(intros = (if (mark == null) p.intros - seriesKey else p.intros + (seriesKey to mark)).entries.toList().takeLast(300).associate { it.key to it.value })
    }

    fun setRoomDraft(draft: RoomDraft?) = updateProfile { it.copy(roomDraft = draft) }

    /** Same format as the web "Exportar perfis" file (WatchX-perfis.json). */
    fun export(): String {
        val profiles = _data.value.profiles.map { p ->
            jsonOf(
                "name" to p.name,
                "color" to p.color,
                "favorites" to JsonArray(p.favorites.map { it.toWebJson(false) }),
                "history" to WxJson.encodeToJsonElement(p.history),
                "addons" to WxJson.encodeToJsonElement(p.addons),
            )
        }
        val root = jsonOf("version" to 1, "profiles" to JsonArray(profiles))
        return kotlinx.serialization.json.Json { prettyPrint = true }.encodeToString(JsonObject.serializer(), root)
    }

    fun import(text: String): Int {
        val root = WxJson.parseToJsonElement(text).obj() ?: error("Arquivo de perfis inválido.")
        if (root.n("version")?.toInt() != 1) error("Arquivo de perfis inválido.")
        val list = root.a("profiles") ?: error("Arquivo de perfis inválido.")
        var count = 0
        for (e in list.take(10)) {
            val o = e.obj() ?: continue
            val name = o.s("name") ?: continue
            val p = create(name)
            val favorites = o.a("favorites")?.mapNotNull { Meta.fromAny(it) }?.take(200) ?: emptyList()
            val history = o.a("history")?.mapNotNull { h ->
                val ho = h.obj() ?: return@mapNotNull null
                val sel = ho.o("selection") ?: return@mapNotNull null
                if (Selection.fromJson(sel) == null) return@mapNotNull null
                val pos = ho.n("position") ?: return@mapNotNull null
                HistoryEntry(sel, pos, ho.n("duration") ?: 0.0, ho["at"].long() ?: 0)
            }?.take(60) ?: emptyList()
            val addons = o.a("addons")?.mapNotNull { a ->
                val ao = a.obj() ?: return@mapNotNull null
                val url = ao.s("url") ?: return@mapNotNull null
                val m = ao.o("manifest") ?: return@mapNotNull null
                if (!url.startsWith("https://") || m.s("id") == null) null else AddonEntry(url, m)
            } ?: emptyList()
            updateProfile(p.id) {
                it.copy(favorites = favorites, history = history, addons = addons, color = o.s("color") ?: it.color)
            }
            count++
        }
        if (count == 0) error("Nenhum perfil encontrado no arquivo.")
        return count
    }
}
