package com.watchx.app.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.encodeToJsonElement
import kotlinx.serialization.json.jsonObject

const val CINEMETA = "https://v3-cinemeta.strem.io/manifest.json"
/** Public Stremio subtitles addon, asked even when not installed. */
const val OPENSUBTITLES = "https://opensubtitles-v3.strem.io/manifest.json"
const val DEFAULT_BROKER = "wss://broker.emqx.io:8084/mqtt"
val PROFILE_COLORS = listOf("#C2B4FF", "#8DDCC4", "#F0B6C6", "#E9CC91", "#91BDFA")

@Serializable
data class Video(
    val id: String,
    val title: String = "",
    val season: Int = 0,
    val episode: Int = 0,
    val released: String = "",
    val thumbnail: String = "",
    val overview: String = "",
) {
    val label: String
        get() = if (season > 0 || episode > 0) "T$season · E$episode" else ""

    companion object {
        fun from(o: JsonObject): Video? {
            val id = o.s("id") ?: return null
            return Video(
                id = id,
                title = o.s("title") ?: o.s("name") ?: "",
                season = o.n("season")?.toInt() ?: 0,
                episode = (o.n("episode") ?: o.n("number"))?.toInt() ?: 0,
                released = o.s("released") ?: o.s("firstAired") ?: "",
                thumbnail = o.s("thumbnail") ?: "",
                overview = o.s("overview") ?: o.s("description") ?: "",
            )
        }
    }
}

@Serializable
data class Meta(
    val id: String,
    val type: String = "movie",
    val name: String = "Sem título",
    val poster: String = "",
    val background: String = "",
    val logo: String = "",
    val description: String = "",
    val releaseInfo: String = "",
    val imdbRating: String = "",
    val genres: List<String> = emptyList(),
    val videos: List<Video> = emptyList(),
    val addon: String? = null,
    val directUrl: String = "",
    val imdbId: String? = null,
    val tmdbId: String? = null,
    val runtime: String = "",
    val cast: List<String> = emptyList(),
) {
    val key get() = "$type:$id"
    val isSeries get() = type == "series"
    val isYoutube get() = type == "youtube"
    val typeLabel get() = when (type) { "series" -> "Série"; "youtube" -> "YouTube"; "channel" -> "Canal"; "tv" -> "TV"; else -> "Filme" }
    val art get() = background.ifEmpty { poster }

    /** IMDb id usable with metahub, when this title has one. */
    private val hubId get() = (imdbId ?: id.substringBefore(':')).lowercase().takeIf { Regex("^tt\\d+$").matches(it) }

    /**
     * Poster candidates, best first. New titles redirect to a metahub server that renders the image on the first
     * request (and often fails it), so lists fall back to other sizes and to the backdrop.
     */
    val posterUrls: List<String>
        get() = listOfNotNull(
            poster.ifEmpty { null }?.let(::secure),
            hubId?.let { "https://images.metahub.space/poster/medium/$it/img" },
            hubId?.let { "https://images.metahub.space/poster/small/$it/img" },
            background.ifEmpty { null }?.let(::secure),
        ).distinct()

    /** Backdrop candidates, best first. */
    val artUrls: List<String>
        get() = listOfNotNull(
            background.ifEmpty { null }?.let(::secure),
            hubId?.let { "https://images.metahub.space/background/medium/$it/img" },
            poster.ifEmpty { null }?.let(::secure),
            hubId?.let { "https://images.metahub.space/poster/medium/$it/img" },
        ).distinct()

    /** JSON in the exact shape the web client uses (room selections, history export). */
    fun toWebJson(withVideos: Boolean = false): JsonObject {
        val base = WxJson.encodeToJsonElement(this).jsonObject.toMutableMap()
        if (!withVideos) base.remove("videos")
        if (logo.isEmpty()) base.remove("logo")
        if (runtime.isEmpty()) base.remove("runtime")
        if (cast.isEmpty()) base.remove("cast")
        return JsonObject(base)
    }

    companion object {
        private fun imdb(v: String?): String? = v?.lowercase()?.takeIf { Regex("^tt\\d+$").matches(it) }
        private fun tmdb(v: String?): String? = v?.removePrefix("tmdb:")?.takeIf { Regex("^\\d+$").matches(it) && it.toLong() > 0 }

        /** Port of the web `E()` normalizer, lenient for any addon payload. */
        fun fromStremio(o: JsonObject, addon: String?): Meta? {
            val id = o["id"].str() ?: return null
            val genres = o.a("genres").strings().ifEmpty { o.a("genre").strings() }
            return Meta(
                id = id,
                type = o.s("type") ?: "movie",
                name = o.s("name") ?: o.s("title") ?: "Sem título",
                poster = o.s("poster") ?: "",
                background = o.s("background") ?: "",
                logo = o.s("logo") ?: "",
                description = o.s("description") ?: "",
                releaseInfo = o.s("releaseInfo") ?: o.s("year") ?: "",
                imdbRating = o.s("imdbRating") ?: "",
                genres = genres,
                videos = o.a("videos")?.mapNotNull { it.obj()?.let(Video::from) } ?: emptyList(),
                addon = addon ?: o.s("addon"),
                directUrl = o.s("directUrl") ?: "",
                imdbId = imdb(o.s("imdb_id") ?: o.s("imdbId") ?: id),
                tmdbId = tmdb(o.s("moviedb_id") ?: o.s("tmdb_id") ?: o.s("tmdbId") ?: id.takeIf { Regex("^tmdb:\\d+$").matches(it) }),
                runtime = o.s("runtime") ?: "",
                cast = o.a("cast").strings(),
            )
        }

        fun fromAny(e: JsonElement?): Meta? = e.obj()?.let { fromStremio(it, null) }

        fun youtube(id: String, title: String = "Vídeo do YouTube") = Meta(
            id = id, type = "youtube", name = title,
            poster = "https://i.ytimg.com/vi/$id/hqdefault.jpg",
        )
    }
}

/** What is being played: media + the raw addon stream object + concrete video id. */
data class Selection(val media: Meta, val source: JsonObject, val videoId: String) {
    val key: String
        get() = if (media.isYoutube || source.s("ytId") != null) "yt:" + (source.s("ytId") ?: media.id)
        else videoId + ":" + (source.s("infoHash") ?: source.s("url") ?: "")

    val stream get() = StreamInfo(source)

    fun toWebJson(): JsonObject = jsonOf(
        "media" to media.toWebJson(false),
        "source" to source,
        "videoId" to videoId,
    )

    companion object {
        fun fromJson(e: JsonElement?): Selection? {
            val o = e.obj() ?: return null
            val media = Meta.fromAny(o["media"]) ?: return null
            val source = o.o("source") ?: return null
            return Selection(media, source, o.s("videoId") ?: media.id)
        }

        fun youtube(id: String, title: String = "Vídeo do YouTube") =
            Selection(Meta.youtube(id, title), jsonOf("ytId" to id), id)

        fun direct(url: String, title: String): Selection {
            val m = Meta(id = "url:$url", type = "movie", name = title.ifBlank { "Meu vídeo" }, directUrl = url)
            return Selection(m, jsonOf("name" to "Link direto", "url" to url), m.id)
        }
    }
}

/** Typed view over a raw Stremio stream object. */
class StreamInfo(val raw: JsonObject) {
    val url get() = raw.s("url")
    val ytId get() = raw.s("ytId")
    val infoHash get() = raw.s("infoHash")?.lowercase()
    val fileIdx get() = raw.n("fileIdx")?.toInt()
    val externalUrl get() = raw.s("externalUrl")
    val name get() = raw.s("name") ?: ""
    val title get() = raw.s("title") ?: raw.s("description") ?: ""
    val hints get() = raw.o("behaviorHints")
    val bingeGroup get() = hints?.s("bingeGroup")
    val filename get() = hints?.s("filename")
    val videoSize get() = hints?.n("videoSize")?.toLong()
    val requestHeaders: Map<String, String>
        get() = hints?.o("proxyHeaders")?.o("request")?.mapNotNull { (k, v) -> v.str()?.let { k to it } }?.toMap() ?: emptyMap()
    val trackers: List<String>
        get() = raw.a("sources").strings().filter { it.startsWith("tracker:") }.map { it.removePrefix("tracker:") }
    val addonName get() = raw.o("_watchx")?.s("addonName") ?: name.lineSequence().firstOrNull().orEmpty()
    val addonUrl get() = raw.o("_watchx")?.s("addonUrl")
    val subtitles: List<SubtitleInfo>
        get() = raw.a("subtitles")?.mapNotNull { it.obj()?.let(SubtitleInfo::from) } ?: emptyList()

    val isTorrent get() = infoHash != null && url == null
    val playable get() = url != null || infoHash != null || ytId != null

    private val text get() = "$name $title ${filename.orEmpty()}"

    val quality: String
        get() {
            val t = text.lowercase()
            return when {
                Regex("2160p|\\b4k\\b|uhd").containsMatchIn(t) -> "4K"
                Regex("1440p").containsMatchIn(t) -> "1440p"
                Regex("1080p|fhd|full ?hd").containsMatchIn(t) -> "1080p"
                Regex("720p|\\bhd\\b").containsMatchIn(t) -> "720p"
                Regex("480p|\\bsd\\b").containsMatchIn(t) -> "480p"
                Regex("\\bcam\\b|hdcam|\\bts\\b|telesync").containsMatchIn(t) -> "CAM"
                else -> ""
            }
        }
    val qualityRank: Int
        get() = when (quality) { "4K" -> 5; "1440p" -> 4; "1080p" -> 3; "720p" -> 2; "480p" -> 1; "CAM" -> -1; else -> 0 }

    val tags: List<String>
        get() {
            val t = text.lowercase()
            val out = mutableListOf<String>()
            if (Regex("dolby ?vision|\\bdv\\b|dovi").containsMatchIn(t)) out += "Dolby Vision"
            else if (Regex("hdr10\\+|hdr10|\\bhdr\\b").containsMatchIn(t)) out += "HDR"
            if (Regex("atmos").containsMatchIn(t)) out += "Atmos"
            if (Regex("x265|hevc|h\\.?265").containsMatchIn(t)) out += "HEVC"
            if (Regex("dublado|dual|pt-br|ptbr|portugu").containsMatchIn(t)) out += "PT-BR"
            return out
        }

    val sizeText: String?
        get() {
            videoSize?.let { return humanSize(it) }
            return Regex("(\\d+(?:[.,]\\d+)?)\\s?(GB|MB|GiB|MiB)", RegexOption.IGNORE_CASE).find(title)?.value
        }
    val seeders: Int?
        get() = Regex("👤\\s?(\\d+)").find(title)?.groupValues?.get(1)?.toIntOrNull()
            ?: Regex("seeds?:?\\s?(\\d+)", RegexOption.IGNORE_CASE).find(title)?.groupValues?.get(1)?.toIntOrNull()

    /** First line of title without emoji stats: usually the release / file name. */
    val headline: String
        get() = title.lineSequence().map { it.trim() }.firstOrNull { it.isNotEmpty() } ?: name
    val detailLines: List<String>
        get() = title.lineSequence().map { it.trim() }.filter { it.isNotEmpty() }.drop(1).toList()
}

private fun humanSize(b: Long): String = when {
    b >= 1L shl 30 -> String.format(java.util.Locale.US, "%.1f GB", b / (1L shl 30).toDouble())
    b >= 1L shl 20 -> String.format(java.util.Locale.US, "%.0f MB", b / (1L shl 20).toDouble())
    else -> "$b B"
}

data class SubtitleInfo(val url: String, val lang: String, val id: String, val name: String = "") {
    val label get() = langLabel(lang)
    val family get() = langFamily(lang)

    companion object {
        fun from(o: JsonObject): SubtitleInfo? {
            val url = o.s("url") ?: return null
            return SubtitleInfo(url, o.s("lang") ?: "und", o.s("id") ?: url, (o.s("subtitleFileName") ?: o.s("releaseGroup") ?: "").take(90))
        }

        /** "pob", "por", "pt-BR" → "pt"; "eng" → "en"… so languages group the way people think of them. */
        fun langFamily(code: String?): String = when (val c = code?.lowercase()?.trim().orEmpty()) {
            "por", "pt", "pob", "pt-br", "ptbr", "pb", "pt_br", "pt-pt" -> "pt"
            "eng", "en", "en-us", "en-gb" -> "en"
            "spa", "es", "es-419", "es-es", "spl" -> "es"
            "fre", "fra", "fr" -> "fr"
            "ger", "deu", "de" -> "de"
            "ita", "it" -> "it"
            "jpn", "ja" -> "ja"
            "kor", "ko" -> "ko"
            "chi", "zho", "zh", "zht", "zhs", "ze" -> "zh"
            "rus", "ru" -> "ru"
            "ara", "ar" -> "ar"
            "und", "" -> ""
            else -> c.substringBefore('-').substringBefore('_')
        }

        /** Sort key: Portuguese, English and Spanish first. */
        fun familyOrder(f: String): Int = when (f) { "pt" -> 0; "en" -> 1; "es" -> 2; "" -> 99; else -> 10 }

        fun langLabel(code: String): String = when (code.lowercase()) {
            "pob", "pt-br", "ptbr", "pb", "pt_br" -> "Português (Brasil)"
            "por", "pt" -> "Português"
            "eng", "en" -> "English"
            "spa", "es" -> "Español"
            "fre", "fra", "fr" -> "Français"
            "ger", "deu", "de" -> "Deutsch"
            "ita", "it" -> "Italiano"
            "jpn", "ja" -> "日本語"
            "kor", "ko" -> "한국어"
            "chi", "zho", "zh" -> "中文"
            "rus", "ru" -> "Русский"
            "ara", "ar" -> "العربية"
            "und", "" -> "Legenda"
            else -> code
        }

        fun isPortuguese(code: String) = code.lowercase() in setOf("por", "pt", "pob", "pt-br", "ptbr", "pb")
    }
}

@Serializable
data class HistoryEntry(
    val selection: JsonObject,
    val position: Double,
    val duration: Double = 0.0,
    val at: Long = 0,
    /** Watched to the credits, or the next episode was started from it. */
    val done: Boolean = false,
) {
    val parsed: Selection? get() = Selection.fromJson(selection)
    /** Counts as watched once the credits start: 92%, the last 2.5 minutes, or marked [done]. */
    val finished get() = done || isFinished(position, duration)
    /** "type:id" of the movie or series this belongs to. */
    val seriesKey: String get() = parsed?.media?.key ?: selection.toString()
    val fraction get() = if (duration > 0) (position / duration).toFloat().coerceIn(0f, 1f) else 0f
}

@Serializable
data class AddonEntry(val url: String, val manifest: JsonObject) {
    val id get() = manifest.s("id") ?: url
    val name get() = manifest.s("name") ?: "Complemento"
    val description get() = manifest.s("description") ?: ""
    val logo get() = manifest.s("logo") ?: manifest.s("icon")
    val version get() = manifest.s("version") ?: ""
    val catalogs: List<CatalogDef>
        get() = manifest.a("catalogs")?.mapNotNull { it.obj()?.let { c -> CatalogDef.from(c, url, name) } } ?: emptyList()
    val resourceNames: List<String>
        get() = manifest.a("resources")?.mapNotNull { it.str() ?: it.obj()?.s("name") } ?: emptyList()
}

data class CatalogDef(
    val addonUrl: String,
    val addonName: String,
    val type: String,
    val id: String,
    val name: String,
    val extras: List<String>,
    val required: List<String>,
    val genreOptions: List<String>,
) {
    val key get() = "$addonUrl|$type|$id"
    val supportsSearch get() = "search" in extras
    val needsExtra get() = required.isNotEmpty()

    companion object {
        fun from(o: JsonObject, url: String, addonName: String): CatalogDef? {
            val type = o.s("type") ?: return null
            val id = o.s("id") ?: return null
            val extraObjs = o.a("extra")?.mapNotNull { it.obj() } ?: emptyList()
            val extras = extraObjs.mapNotNull { it.s("name") } + o.a("extraSupported").strings() + o.a("extraRequired").strings()
            val required = extraObjs.filter { it["isRequired"].bool() }.mapNotNull { it.s("name") } + o.a("extraRequired").strings()
            val genres = extraObjs.firstOrNull { it.s("name") == "genre" }?.a("options").strings()
            return CatalogDef(url, addonName, type, id, o.s("name") ?: id, extras.distinct(), required.distinct(), genres)
        }
    }
}

@Serializable
data class Settings(
    val broker: String = DEFAULT_BROKER,
    val streamingServer: String = "",
    val youtubeKey: String = "",
    val turnUrl: String = "",
    val turnUser: String = "",
    val turnPassword: String = "",
    // Android-only preferences (ignored by the web client)
    val autoplayNext: Boolean = true,
    val subtitleLang: String = "por",
    val subtitleScale: Float = 1f,
    val resizeMode: Int = 0,
    val torrentEngine: Boolean = true,
    val skipSeconds: Int = 10,
    /** Openings: "button" shows Pular abertura, "auto" skips the ones with known times, "off" hides it. */
    val skipIntro: String = "button",
    /** Jump used by Pular abertura when the opening's times are unknown. */
    val introSeconds: Int = 85,
)

/** Where a series' opening was skipped last time, learned per series. */
@Serializable
data class IntroMark(val start: Long, val length: Long)

@Serializable
data class ChatMessage(
    val id: String,
    val sender: String = "",
    val name: String = "Convidado",
    val text: String = "",
    val time: Long = 0,
    val system: Boolean = false,
)

@Serializable
data class Poll(
    val id: String,
    val question: String = "O que vamos assistir?",
    val options: List<String> = emptyList(),
    val votes: Map<String, String> = emptyMap(),
    val closed: Boolean = false,
)

@Serializable
data class RoomDraft(
    val invite: String,
    val name: String,
    val selection: JsonObject? = null,
    val position: Double = 0.0,
    val poll: Poll? = null,
    val queue: List<JsonObject> = emptyList(),
    val chat: List<ChatMessage> = emptyList(),
)

@Serializable
data class Profile(
    val id: String,
    val name: String,
    val color: String = PROFILE_COLORS[0],
    val favorites: List<Meta> = emptyList(),
    val history: List<HistoryEntry> = emptyList(),
    val addons: List<AddonEntry> = emptyList(),
    val settings: Settings = Settings(),
    val publicKey: String? = null,
    val privateKey: String? = null,
    val roomDraft: RoomDraft? = null,
    val lastInvite: String? = null,
    val lastRoomName: String? = null,
    /** Local file with the profile picture (stays on this device). */
    val photo: String? = null,
    /** Openings learned per series ("type:id"). */
    val intros: Map<String, IntroMark> = emptyMap(),
) {
    fun isFavorite(m: Meta) = favorites.any { it.id == m.id && it.type == m.type }
    /** One card per series (its latest episode), and none once that episode was watched to the credits. */
    val continueWatching get() = history.sortedByDescending { it.at }.distinctBy { it.seriesKey }.filter { !it.finished }
    val finished get() = history.filter { it.finished }
    fun progressFor(videoId: String, type: String): HistoryEntry? =
        history.firstOrNull { it.parsed?.let { s -> s.videoId == videoId && s.media.type == type } == true }
}

@Serializable
data class AppData(val activeId: String = "", val profiles: List<Profile> = emptyList())

fun JsonElement?.toLongMs(): Long = (this as? JsonPrimitive)?.let { it.num()?.toLong() } ?: 0L

fun List<JsonObject>.toJsonArray() = JsonArray(this)

/** Stream object with the addon subtitles appended (what the web stores as `source`). */
fun withSubtitles(stream: JsonObject, subs: List<JsonObject>): JsonObject {
    if (subs.isEmpty()) return stream
    val existing = stream.a("subtitles")?.toList() ?: emptyList()
    // Keep only what playback needs, at most 48 entries, Portuguese/English/Spanish first: the selection travels in
    // room messages and in history.
    val slim = subs.filter { it.s("url") != null }.distinctBy { it.s("url") }
        .sortedBy { SubtitleInfo.familyOrder(SubtitleInfo.langFamily(it.s("lang"))) }
        .take(48)
        .map { o ->
            JsonObject(buildMap {
                put("id", JsonPrimitive(o.s("id") ?: o.s("url")!!))
                put("url", JsonPrimitive(o.s("url")!!))
                put("lang", JsonPrimitive(o.s("lang") ?: "und"))
                (o.s("subtitleFileName") ?: o.s("releaseGroup"))?.let { put("subtitleFileName", JsonPrimitive(it.take(90))) }
            })
        }
    return JsonObject(stream + ("subtitles" to JsonArray(existing + slim)))
}

/** Addons sometimes send http:// or protocol-relative artwork; most of those hosts also serve HTTPS. */
fun secure(url: String): String = when {
    url.startsWith("//") -> "https:$url"
    url.startsWith("http://", ignoreCase = true) && !url.contains("://localhost") && !url.contains("://127.") && !url.contains("://192.168.") -> "https://" + url.substring(7)
    else -> url
}

/** Same rule on the site (lib/media.js isFinished). */
fun isFinished(position: Double, duration: Double): Boolean =
    duration > 0 && (position >= duration * 0.92 || (duration >= 600_000 && duration - position <= 150_000))
