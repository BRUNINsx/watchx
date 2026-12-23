package com.watchx.app.core

import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import okhttp3.OkHttpClient

/** A part of an episode that can be skipped: "op" (opening), "ed" (ending) or "recap". Times in ms. */
data class SkipSegment(val type: String, val start: Long, val end: Long)

/**
 * Opening and ending times of anime episodes from AniSkip (crowd-sourced, per MyAnimeList episode).
 * Kitsu, MAL and AniList ids map directly; IMDb ids go through ani.zip and only when the season and episode
 * match. AniSkip is asked with the real episode length, so a wrong match finds nothing instead of wrong times.
 */
class AniSkip(private val http: OkHttpClient) {
    private val malCache = HashMap<String, Pair<Int, Map<String, Int>>?>()

    private fun looksAnime(m: Meta) = m.type == "anime" ||
        m.genres.any { it.equals("Anime", true) || it.equals("Animation", true) || it.equals("Animação", true) }

    /** MyAnimeList id and episode number for a WatchX video id, or null when unknown. */
    suspend fun malEpisode(m: Meta, videoId: String): Pair<Int, Int>? {
        val parts = videoId.split(":")
        when (parts.firstOrNull()) {
            "mal" -> return parts.getOrNull(1)?.toIntOrNull()?.let { it to (parts.getOrNull(2)?.toIntOrNull() ?: 1) }
            "kitsu", "anilist" -> {
                val id = parts.getOrNull(1) ?: return null
                val (mal, _) = mapping("${parts[0]}_id", id) ?: return null
                return mal to (parts.getOrNull(2)?.toIntOrNull() ?: 1)
            }
        }
        val imdb = parts.firstOrNull()?.takeIf { it.matches(Regex("tt\\d+")) } ?: return null
        if (!looksAnime(m)) return null
        val season = parts.getOrNull(1)?.toIntOrNull() ?: return null
        val episode = parts.getOrNull(2)?.toIntOrNull() ?: return null
        val (mal, eps) = mapping("imdb_id", imdb) ?: return null
        val ep = eps["$season:$episode"] ?: return null
        return mal to ep
    }

    /** ani.zip: MAL id plus "season:episode" (TVDB numbering) to MAL episode number. */
    private suspend fun mapping(key: String, id: String): Pair<Int, Map<String, Int>>? {
        val cacheKey = "$key=$id"
        if (malCache.containsKey(cacheKey)) return malCache[cacheKey]
        val r = runCatching { http.getJson("https://api.ani.zip/mappings?$key=$id") }.getOrNull()
        val mal = r?.o("mappings")?.get("mal_id")?.jsonPrimitive?.intOrNull
        val eps = HashMap<String, Int>()
        r?.o("episodes")?.forEach { (k, v) ->
            val n = k.toIntOrNull() ?: return@forEach
            val o = v as? JsonObject ?: return@forEach
            val s = o["seasonNumber"]?.jsonPrimitive?.intOrNull ?: return@forEach
            val e = o["episodeNumber"]?.jsonPrimitive?.intOrNull ?: return@forEach
            eps.putIfAbsent("$s:$e", n)
        }
        val out = mal?.let { it to eps }
        if (r != null) malCache[cacheKey] = out
        return out
    }

    suspend fun segments(m: Meta, videoId: String, durationMs: Long): List<SkipSegment> {
        if (durationMs < 60_000) return emptyList()
        val (mal, ep) = malEpisode(m, videoId) ?: return emptyList()
        val types = listOf("op", "ed", "mixed-op", "mixed-ed", "recap").joinToString("&") { "types=$it" }
        val r = runCatching { http.getJson("https://api.aniskip.com/v2/skip-times/$mal/$ep?$types&episodeLength=${durationMs / 1000}") }.getOrNull()
            ?: return emptyList()
        return parseAniSkip(r)
    }

    companion object {
        fun parseAniSkip(r: JsonObject): List<SkipSegment> {
            // "mixed-op"/"mixed-ed" (opening over scenes) only when no plain one overlaps it.
            val all = runCatching { r["results"]?.jsonArray }.getOrNull().orEmpty().mapNotNull { e ->
                val o = e.jsonObject
                val iv = o["interval"]?.jsonObject ?: return@mapNotNull null
                val s = iv["startTime"]?.jsonPrimitive?.doubleOrNull ?: return@mapNotNull null
                val t = iv["endTime"]?.jsonPrimitive?.doubleOrNull ?: return@mapNotNull null
                val type = when (o["skipType"]?.jsonPrimitive?.contentOrNull) {
                    "op", "mixed-op" -> "op"
                    "ed", "mixed-ed" -> "ed"
                    "recap" -> "recap"
                    else -> return@mapNotNull null
                }
                if (t - s < 5) null else (o["skipType"]?.jsonPrimitive?.contentOrNull?.startsWith("mixed") == true) to
                    SkipSegment(type, (s * 1000).toLong(), (t * 1000).toLong())
            }
            val plain = all.filter { !it.first }.map { it.second }
            val mixed = all.filter { it.first }.map { it.second }
                .filter { m -> plain.none { p -> p.type == m.type && p.start < m.end && m.start < p.end } }
            return (plain + mixed).sortedBy { it.start }
        }
    }
}
