package com.watchx.app.core

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.json.JsonObject
import okhttp3.Call
import okhttp3.Callback
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import java.io.IOException
import java.net.URI
import java.net.URLEncoder
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

class UserError(message: String) : Exception(message)

suspend fun Call.await(): Response = suspendCancellableCoroutine { cont ->
    enqueue(object : Callback {
        override fun onFailure(call: Call, e: IOException) { if (!cont.isCancelled) cont.resumeWithException(e) }
        override fun onResponse(call: Call, response: Response) { cont.resume(response) }
    })
    cont.invokeOnCancellation { runCatching { cancel() } }
}

suspend fun OkHttpClient.getJson(url: String, fresh: Boolean = false): JsonObject {
    val req = Request.Builder().url(url)
        .header("Accept", "application/json")
        .apply { if (fresh) header("Cache-Control", "no-cache") }
        .build()
    val res = try { newCall(req).await() } catch (e: IOException) {
        throw UserError("O servidor não respondeu. Verifique sua conexão e tente novamente.")
    }
    return res.use {
        if (!it.isSuccessful) throw UserError("O servidor respondeu ${it.code}. Tente novamente.")
        val body = withContext(Dispatchers.IO) { it.body?.string().orEmpty() }
        WxJson.parseToJsonElement(body).obj() ?: throw UserError("Resposta inválida do servidor.")
    }
}

data class StreamResult(
    val sources: List<JsonObject>,
    val subtitles: List<JsonObject>,
    val errors: List<String>,
    val consulted: List<String>,
    val responded: List<String>,
)

/** Stremio addon protocol client (catalog, meta, stream, subtitles). Port of the web client. */
class Stremio(private val http: OkHttpClient) {

    fun manifestUrl(input: String): String {
        var t = input.trim()
            .replace(Regex("^(https?)//", RegexOption.IGNORE_CASE), "$1://")
            .replace(Regex("^stremio://", RegexOption.IGNORE_CASE), "https://")
        if (!Regex("^https?://", RegexOption.IGNORE_CASE).containsMatchIn(t)) throw UserError("Use o link HTTPS do complemento.")
        val u = runCatching { URI(t) }.getOrElse { throw UserError("Link inválido.") }
        if (u.userInfo != null) throw UserError("Link inválido.")
        var path = (u.rawPath ?: "").trimEnd('/')
        if (!path.endsWith("/manifest.json")) path += "/manifest.json"
        t = URI(u.scheme, u.rawAuthority, null, null, null).toString() + path + (u.rawQuery?.let { "?$it" } ?: "")
        return t
    }

    fun resourceUrl(manifest: String, resource: String): String {
        val base = manifestUrl(manifest)
        val q = base.indexOf('?')
        val path = if (q >= 0) base.substring(0, q) else base
        return path.removeSuffix("/manifest.json") + "/" + resource
    }

    suspend fun install(input: String): AddonEntry {
        val url = manifestUrl(input)
        val m = http.getJson(url, fresh = true)
        if (m.s("id") == null || m.s("name") == null || m.a("resources") == null)
            throw UserError("Este link não contém um complemento Stremio válido.")
        return AddonEntry(url, m)
    }

    fun supports(a: AddonEntry, resource: String, type: String, id: String = ""): Boolean {
        val m = a.manifest
        fun typeOk(types: List<String>) = types.isEmpty() || type in types
        fun prefixOk(prefixes: List<String>) = resource == "catalog" || id.isEmpty() || prefixes.isEmpty() || prefixes.any { id.startsWith(it) }
        return m.a("resources")?.any { r ->
            val s = r.str()
            if (s != null) s == resource && typeOk(m.a("types").strings()) && prefixOk(m.a("idPrefixes").strings())
            else {
                val o = r.obj() ?: return@any false
                o.s("name") == resource &&
                    typeOk(o.a("types")?.strings() ?: m.a("types").strings()) &&
                    prefixOk(o.a("idPrefixes")?.strings() ?: m.a("idPrefixes").strings())
            }
        } ?: false
    }

    private fun enc(s: String) = URLEncoder.encode(s, "UTF-8").replace("+", "%20")
    private fun encId(s: String) = enc(s).replace("%3A", ":", ignoreCase = true)

    suspend fun catalog(
        type: String = "movie",
        search: String = "",
        addon: String = CINEMETA,
        id: String = "top",
        skip: Int = 0,
        genre: String = "",
    ): List<Meta> {
        val extra = buildList {
            if (search.isNotEmpty()) add("search=" + enc(search))
            if (genre.isNotEmpty()) add("genre=" + enc(genre))
            if (skip > 0) add("skip=$skip")
        }
        val path = "catalog/${enc(type)}/${enc(id)}" + (if (extra.isNotEmpty()) "/" + extra.joinToString("&") else "") + ".json"
        val data = http.getJson(resourceUrl(addon, path))
        return data.a("metas")?.mapNotNull { it.obj()?.let { o -> Meta.fromStremio(o, addon) } } ?: emptyList()
    }

    suspend fun search(addons: List<AddonEntry>, type: String, query: String, skip: Int = 0): List<Meta> = coroutineScope {
        val targets = addons.filter { it.url != CINEMETA }.flatMap { a ->
            a.catalogs.filter { it.type == type && it.supportsSearch }.map { a.url to it.id }
        } + (CINEMETA to "top")
        var ok = 0
        var last: Throwable? = null
        val results = targets.map { (url, id) ->
            async {
                runCatching { catalog(type, query, url, id, skip) }
                    .onSuccess { ok++ }.onFailure { last = it }.getOrDefault(emptyList())
            }
        }.awaitAll()
        if (ok == 0 && last != null) throw last!!
        val seen = HashSet<String>()
        results.flatten().filter { seen.add(it.key) }
    }

    suspend fun meta(m: Meta, addons: List<AddonEntry>): Meta {
        if (m.directUrl.isNotEmpty() || m.isYoutube) return m
        val urls = (listOf(m.addon ?: CINEMETA) + addons.filter { supports(it, "meta", m.type, m.id) }.map { it.url } + CINEMETA).distinct()
        for (u in urls) {
            val r = runCatching { http.getJson(resourceUrl(u, "meta/${enc(m.type)}/${enc(m.id)}.json")) }.getOrNull() ?: continue
            val full = r.o("meta")?.let { Meta.fromStremio(it, u) } ?: continue
            return full.copy(
                imdbId = full.imdbId ?: m.imdbId,
                tmdbId = full.tmdbId ?: m.tmdbId,
                poster = full.poster.ifEmpty { m.poster },
                background = full.background.ifEmpty { m.background },
            )
        }
        return m
    }

    /** Port of `D()`: the concrete video id for a movie or the chosen/first episode. */
    fun videoId(m: Meta, chosen: String? = null): String =
        if (m.isSeries) chosen ?: m.videos.firstOrNull { it.season > 0 }?.id ?: m.videos.firstOrNull()?.id ?: m.id
        else m.id

    /** Port of `O()`: equivalent ids (imdb / tmdb) to query stream addons with. */
    fun candidateIds(m: Meta, chosen: String?): List<String> {
        val n = videoId(m, chosen)
        val imdb = m.imdbId ?: Regex("^tt\\d+$").find(m.id.lowercase())?.value
        val tmdb = m.tmdbId
        val ids = listOfNotNull(m.id, imdb, tmdb?.let { "tmdb:$it" })
        if (!m.isSeries) return (listOf(n) + ids).distinct()
        val match = Regex(":(\\d+):(\\d+)$").find(n) ?: return listOf(n)
        val base = n.dropLast(match.value.length)
        return if (base in ids) (listOf(n) + ids.map { it + match.value }).distinct() else listOf(n)
    }

    suspend fun streams(m: Meta, chosen: String?, addons: List<AddonEntry>): StreamResult = coroutineScope {
        if (m.directUrl.isNotEmpty()) return@coroutineScope StreamResult(
            listOf(jsonOf("name" to "WatchX", "title" to "Assistir agora · HTTPS", "url" to m.directUrl)),
            emptyList(), emptyList(), listOf("Cinema aberto"), listOf("Cinema aberto"),
        )
        if (m.isYoutube) return@coroutineScope StreamResult(listOf(jsonOf("ytId" to m.id)), emptyList(), emptyList(), listOf("YouTube"), listOf("YouTube"))
        val vid = videoId(m, chosen)
        val ids = candidateIds(m, vid)
        val streamAddons = addons.filter { a -> ids.any { supports(a, "stream", m.type, it) } }
        val errors = mutableListOf<String>()
        val responded = mutableListOf<String>()
        val streamJobs = streamAddons.map { a ->
            async {
                val name = a.name
                val errs = mutableListOf<String>()
                for (id in ids.filter { supports(a, "stream", m.type, it) }) {
                    try {
                        val data = http.getJson(resourceUrl(a.url, "stream/${enc(m.type)}/${encId(id)}.json"), fresh = true)
                        val arr = data.a("streams") ?: throw UserError("Resposta de fontes inválida.")
                        synchronized(responded) { if (name !in responded) responded += name }
                        val list = arr.mapNotNull { it.obj() }
                        if (list.isNotEmpty()) return@async list.map { s ->
                            var o = s
                            if (o.s("name") == null) o = o.plus("name", name)
                            o.plus("_watchx", jsonOf("addonId" to a.id, "addonUrl" to a.url, "addonName" to name, "videoId" to id))
                        }
                    } catch (e: Exception) {
                        errs += "$name: ${e.message ?: "falhou"}"
                    }
                }
                synchronized(errors) { errors += errs }
                emptyList()
            }
        }
        val subJob = async { subtitles(m, vid, addons) }
        StreamResult(
            sources = streamJobs.awaitAll().flatten(),
            subtitles = subJob.await(),
            errors = errors,
            consulted = streamAddons.map { it.name },
            responded = responded,
        )
    }

    /**
     * Subtitles for a video from the installed subtitle addons. OpenSubtitles (public Stremio addon) is always asked
     * too, so every title gets subtitles in several languages without installing anything.
     */
    suspend fun subtitles(m: Meta, chosen: String?, addons: List<AddonEntry>): List<JsonObject> = coroutineScope {
        if (m.isYoutube || m.directUrl.isNotEmpty()) return@coroutineScope emptyList()
        val vid = videoId(m, chosen)
        val imdbVid = candidateIds(m, vid).firstOrNull { it.startsWith("tt") }
        val targets = addons.filter { supports(it, "subtitles", m.type, vid) }.map { it.url to vid }.toMutableList()
        if (imdbVid != null && targets.none { it.first.contains("opensubtitles", true) }) targets += OPENSUBTITLES to imdbVid
        targets.map { (url, id) ->
            async {
                runCatching {
                    withTimeoutOrNull(12_000) {
                        http.getJson(resourceUrl(url, "subtitles/${enc(m.type)}/${encId(id)}.json")).a("subtitles")
                            ?.mapNotNull { it.obj() }?.filter { it.s("url")?.startsWith("http") == true }
                    } ?: emptyList()
                }.getOrDefault(emptyList())
            }
        }.awaitAll().flatten().distinctBy { it.s("url") }
    }

    /** Port of `k()`: the video id the chosen stream actually answered for. */
    fun streamVideoId(m: Meta, chosen: String?, stream: JsonObject): String {
        val r = stream.o("_watchx")?.s("videoId")
        return if (r != null && r in candidateIds(m, chosen)) r else videoId(m, chosen)
    }
}
