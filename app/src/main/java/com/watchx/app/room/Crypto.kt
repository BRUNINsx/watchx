package com.watchx.app.room

import com.watchx.app.core.UserError
import com.watchx.app.core.WxJson
import com.watchx.app.core.jsonOf
import com.watchx.app.core.n
import com.watchx.app.core.randomId
import com.watchx.app.core.s
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import java.net.URI
import java.net.URLDecoder
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.MessageDigest
import java.security.PrivateKey
import java.security.PublicKey
import java.security.SecureRandom
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.security.spec.PKCS8EncodedKeySpec
import java.security.spec.X509EncodedKeySpec
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/*
 * Wire-compatible port of the WatchX web room crypto:
 *  - identity: ECDSA P-256, public key = base64url(SPKI), id = base64url(sha256(SPKI))[0..22]
 *  - invite: base64url(JSON{v:1,k:secret,h:hostKey,b:broker}), topic = watchx/v1/base64url(sha256(secret))
 *  - envelope: iv(12) || AES-256-GCM(JSON{payload, signature(DER, base64url)})
 */

internal val rng = SecureRandom()

fun b64u(bytes: ByteArray): String = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes)
fun unb64u(s: String): ByteArray = Base64.getUrlDecoder().decode(s.trim().trimEnd('=').replace('+', '-').replace('/', '_'))
fun sha256(b: ByteArray): ByteArray = MessageDigest.getInstance("SHA-256").digest(b)
fun randomBytes(n: Int) = ByteArray(n).also { rng.nextBytes(it) }

private fun ecPublic(spki: ByteArray): PublicKey = KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(spki))

class Identity private constructor(val publicText: String, val id: String, private val key: PrivateKey) {
    fun sign(data: ByteArray): ByteArray = Signature.getInstance("SHA256withECDSA").run {
        initSign(key); update(data); sign()
    }

    companion object {
        /** Returns identity plus (publicKey, privateKey) texts to persist when freshly generated. */
        fun load(publicKey: String?, privateKey: String?): Pair<Identity, Pair<String, String>?> {
            if (publicKey != null && privateKey != null) {
                runCatching {
                    val priv = KeyFactory.getInstance("EC").generatePrivate(PKCS8EncodedKeySpec(unb64u(privateKey)))
                    return Identity(publicKey, idOf(publicKey), priv) to null
                }
            }
            val g = KeyPairGenerator.getInstance("EC").apply { initialize(ECGenParameterSpec("secp256r1"), rng) }
            val kp = g.generateKeyPair()
            val pub = b64u(kp.public.encoded)
            val priv = b64u(kp.private.encoded)
            return Identity(pub, idOf(pub), kp.private) to (pub to priv)
        }

        fun idOf(publicText: String): String = b64u(sha256(unb64u(publicText))).take(22)
    }
}

class Invite(val secret: ByteArray, val host: String, val broker: String) {
    val topic: String
    val shortId: String
    val encoded: String

    init {
        val r = b64u(sha256(secret))
        topic = "watchx/v1/$r"
        shortId = r.take(6).uppercase()
        val json = "{\"v\":1,\"k\":" + q(b64u(secret)) + ",\"h\":" + q(host) + ",\"b\":" + q(broker) + "}"
        encoded = b64u(json.toByteArray(Charsets.UTF_8))
    }

    val webLink get() = "$WEB_ORIGIN/#join=$encoded"
    val appLink get() = "watchx://join/$encoded"

    companion object {
        const val WEB_ORIGIN = "https://watchx.bnzeraz.chatgpt.site"

        private fun q(s: String) = WxJson.encodeToString(kotlinx.serialization.json.JsonPrimitive.serializer(), kotlinx.serialization.json.JsonPrimitive(s))

        fun create(host: String, broker: String) = Invite(randomBytes(32), host, broker)

        /** Accepts a web link (…/#join=…), watchx://join/… or the bare code. */
        fun parse(input: String, allowInsecure: Boolean = false): Invite {
            var t = input.trim()
            if (t.contains("#join=")) t = t.substringAfter("#join=").substringBefore('&')
            else if (t.contains("watchx://join/")) t = t.substringAfter("watchx://join/")
            t = URLDecoder.decode(t, "UTF-8").split(Regex("\\s")).first()
            val obj = runCatching { WxJson.parseToJsonElement(String(unb64u(t), Charsets.UTF_8)).jsonObject }
                .getOrElse { throw UserError("Convite inválido. Confira o link enviado.") }
            val k = runCatching { unb64u(obj.s("k")!!) }.getOrNull()
            if (obj.n("v")?.toInt() != 1 || k == null || k.size != 32) throw UserError("Convite inválido ou de outra versão.")
            val broker = obj.s("b") ?: throw UserError("Servidor do convite inválido.")
            val u = runCatching { URI(broker) }.getOrElse { throw UserError("Servidor do convite inválido.") }
            if ((u.scheme != "wss" && !(allowInsecure && u.scheme == "ws")) || u.userInfo != null) throw UserError("Servidor do convite inválido.")
            val host = obj.s("h") ?: throw UserError("Convite inválido.")
            runCatching { ecPublic(unb64u(host)) }.getOrElse { throw UserError("Convite inválido.") }
            return Invite(k, host, broker)
        }
    }
}

data class Opened(val sender: String, val publicKey: String, val event: JsonObject)

class Envelope(invite: Invite, private val identity: Identity, private val now: () -> Long = System::currentTimeMillis) {
    private val key = SecretKeySpec(invite.secret, "AES")
    private val seen = LinkedHashSet<String>()
    private val keys = HashMap<String, PublicKey>()

    fun seal(event: JsonObject): ByteArray {
        val payload = WxJson.encodeToString(
            JsonObject.serializer(),
            jsonOf("key" to identity.publicText, "time" to now(), "id" to randomId(), "event" to event),
        )
        val signature = b64u(identity.sign(payload.toByteArray(Charsets.UTF_8)))
        val body = WxJson.encodeToString(JsonObject.serializer(), jsonOf("payload" to payload, "signature" to signature))
        val iv = randomBytes(12)
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key, GCMParameterSpec(128, iv)) }
        return iv + c.doFinal(body.toByteArray(Charsets.UTF_8))
    }

    @Synchronized
    fun open(bytes: ByteArray, retained: Boolean = false): Opened? = try {
        if (bytes.size < 29 || bytes.size > 196608) null
        else {
            val c = Cipher.getInstance("AES/GCM/NoPadding").apply {
                init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
            }
            val outer = WxJson.parseToJsonElement(String(c.doFinal(bytes, 12, bytes.size - 12), Charsets.UTF_8)).jsonObject
            val payloadText = outer.s("payload")!!
            val inner = WxJson.parseToJsonElement(payloadText).jsonObject
            val age = now() - (inner.n("time") ?: Double.NaN).toLong()
            val id = inner.s("id")
            val pubText = inner.s("key")
            if (id == null || pubText == null || age < -120_000 || age > (if (retained) 86_400_000L else 300_000L) || id in seen) null
            else {
                val pub = keys.getOrPut(pubText) { if (keys.size > 100) keys.clear(); ecPublic(unb64u(pubText)) }
                val ok = Signature.getInstance("SHA256withECDSA").run {
                    initVerify(pub); update(payloadText.toByteArray(Charsets.UTF_8)); verify(unb64u(outer.s("signature")!!))
                }
                if (!ok) null else {
                    seen += id
                    if (seen.size > 2048) seen.remove(seen.first())
                    val ev = inner["event"] as? JsonObject ?: return null
                    Opened(Identity.idOf(pubText), pubText, ev)
                }
            }
        }
    } catch (_: Exception) {
        null
    }
}

fun JsonElement?.asObj() = this as? JsonObject
