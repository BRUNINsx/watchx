package com.watchx.app.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.longOrNull

val WxJson = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
    encodeDefaults = true
    isLenient = true
    coerceInputValues = true
}

/** Lenient readers for JSON coming from addons and from other WatchX clients. */
fun JsonElement?.obj(): JsonObject? = this as? JsonObject
fun JsonElement?.arr(): JsonArray? = this as? JsonArray

fun JsonElement?.str(): String? = when (this) {
    null, JsonNull -> null
    is JsonPrimitive -> contentOrNull
    else -> null
}

fun JsonElement?.num(): Double? = when (this) {
    is JsonPrimitive -> doubleOrNull ?: contentOrNull?.toDoubleOrNull()
    else -> null
}

fun JsonElement?.long(): Long? = when (this) {
    is JsonPrimitive -> longOrNull ?: doubleOrNull?.toLong() ?: contentOrNull?.toLongOrNull()
    else -> null
}

fun JsonElement?.bool(): Boolean = when (this) {
    is JsonPrimitive -> booleanOrNull ?: (contentOrNull == "true")
    else -> false
}

fun JsonObject.s(key: String): String? = this[key].str()?.takeIf { it.isNotEmpty() }
fun JsonObject.n(key: String): Double? = this[key].num()
fun JsonObject.o(key: String): JsonObject? = this[key].obj()
fun JsonObject.a(key: String): JsonArray? = this[key].arr()

fun JsonArray?.strings(): List<String> = this?.mapNotNull { it.str() } ?: emptyList()

fun jsonOf(vararg pairs: Pair<String, Any?>): JsonObject = JsonObject(
    pairs.filter { it.second != null }.associate { (k, v) -> k to toElement(v) }
)

fun toElement(v: Any?): JsonElement = when (v) {
    null -> JsonNull
    is JsonElement -> v
    is String -> JsonPrimitive(v)
    is Number -> JsonPrimitive(v)
    is Boolean -> JsonPrimitive(v)
    is Map<*, *> -> JsonObject(v.entries.associate { (k, x) -> k.toString() to toElement(x) })
    is Iterable<*> -> JsonArray(v.map { toElement(it) })
    else -> JsonPrimitive(v.toString())
}

fun JsonObject.plus(key: String, value: Any?): JsonObject =
    JsonObject(this.toMutableMap().apply { if (value == null) remove(key) else put(key, toElement(value)) })
