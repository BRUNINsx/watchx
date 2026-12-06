package com.watchx.app.room

import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import okio.ByteString
import okio.ByteString.Companion.toByteString
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

/**
 * Minimal MQTT 3.1.1 client over WebSocket, byte-for-byte equivalent to the web client:
 * QoS1 subscribe to `topic/#`, retained `state`, last-will `bye` on `topic/events`.
 */
class MqttWire(
    private val http: OkHttpClient,
    private val url: String,
    private val topic: String,
    private val will: ByteArray,
    private val receive: (topic: String, payload: ByteArray, retained: Boolean) -> Unit,
    private val status: (connected: Boolean, text: String) -> Unit,
) {
    private val exec = Executors.newSingleThreadScheduledExecutor { r -> Thread(r, "wx-mqtt").apply { isDaemon = true } }
    @Volatile var connected = false; private set
    @Volatile private var socket: WebSocket? = null
    @Volatile private var stopped = false
    private var pending = ByteArray(0)
    private var packetId = 1
    private var attempt = 0
    private var ping: ScheduledFuture<*>? = null
    private var retry: ScheduledFuture<*>? = null
    private var connectTimeout: ScheduledFuture<*>? = null

    private fun onLoop(block: () -> Unit) {
        if (exec.isShutdown) return
        try { exec.execute(block) } catch (_: java.util.concurrent.RejectedExecutionException) {}
    }

    fun start() = onLoop { stopped = false; connect() }

    private fun next(): Int { packetId = (packetId % 65535) + 1; return packetId }

    private fun str(s: String): ByteArray {
        val b = s.toByteArray(Charsets.UTF_8)
        return byteArrayOf((b.size shr 8).toByte(), (b.size and 255).toByte()) + b
    }

    private fun u16(v: Int) = byteArrayOf((v shr 8).toByte(), (v and 255).toByte())

    private fun frame(type: Int, body: ByteArray): ByteArray {
        val out = ByteArrayOutputStream()
        out.write(type)
        var n = body.size
        do {
            var d = n % 128
            n /= 128
            if (n > 0) d = d or 128
            out.write(d)
        } while (n > 0)
        out.write(body)
        return out.toByteArray()
    }

    private fun send(type: Int, body: ByteArray) {
        socket?.send(frame(type, body).toByteString())
    }

    private fun connect() {
        if (stopped) return
        status(false, if (attempt > 0) "Reconectando…" else "Conectando…")
        pending = ByteArray(0)
        val req = runCatching {
            Request.Builder().url(url.replaceFirst("wss://", "https://").replaceFirst("ws://", "http://"))
                .header("Sec-WebSocket-Protocol", "mqtt").build()
        }.getOrElse { lost(); return }
        val listener = object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) = onLoop {
                if (webSocket !== socket) return@onLoop
                val clientId = "wx-android-" + java.lang.Long.toString(rng.nextLong() and Long.MAX_VALUE, 36).take(14)
                send(
                    16,
                    str("MQTT") + byteArrayOf(4, 46, 0, 30) + str(clientId) + str("$topic/events") + u16(will.size) + will,
                )
            }

            override fun onMessage(webSocket: WebSocket, bytes: ByteString) = onLoop {
                if (webSocket === socket) consume(bytes.toByteArray())
            }

            override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                webSocket.close(1000, null)
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) = onLoop {
                if (webSocket === socket) lost()
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) = onLoop {
                if (webSocket === socket) lost()
            }
        }
        socket = http.newWebSocket(req, listener)
        val s = socket
        connectTimeout?.cancel(false)
        connectTimeout = exec.schedule({ if (!connected && s === socket) s?.cancel() }, 18, TimeUnit.SECONDS)
    }

    private fun lost() {
        if (stopped) return
        connected = false
        ping?.cancel(false)
        socket = null
        status(false, "Reconectando…")
        retry?.cancel(false)
        val delay = minOf(30_000L, 1000L * (1L shl minOf(attempt, 5)))
        retry = exec.schedule({ attempt++; connect() }, delay, TimeUnit.MILLISECONDS)
    }

    private fun consume(chunk: ByteArray) {
        if (chunk.size + pending.size > 524_288) { socket?.cancel(); return }
        pending += chunk
        var t = 0
        while (t < pending.size) {
            val start = t
            if (pending.size - t < 2) break
            val header = pending[t++].toInt() and 255
            var len = 0
            var mul = 1
            var digits = 0
            var incomplete = false
            var b: Int
            do {
                if (t >= pending.size) { incomplete = true; break }
                b = pending[t++].toInt() and 255
                len += (b and 127) * mul
                mul *= 128
                if (++digits > 4 || len > 262_144) { socket?.cancel(); return }
            } while (b and 128 != 0)
            if (incomplete || pending.size - t < len) { t = start; break }
            val body = pending.copyOfRange(t, t + len)
            t += len
            handle(header, body)
        }
        pending = pending.copyOfRange(t, pending.size)
    }

    private fun handle(header: Int, body: ByteArray) {
        when (header shr 4) {
            2 -> { // CONNACK
                if (body.size < 2 || body[1].toInt() != 0) { socket?.cancel(); return }
                send(130, u16(next()) + str("$topic/#") + byteArrayOf(1))
            }
            9 -> { // SUBACK
                if (body.size < 3 || (body[2].toInt() and 255) == 128) { socket?.cancel(); return }
                connected = true
                attempt = 0
                connectTimeout?.cancel(false)
                status(true, "Conectado")
                ping?.cancel(false)
                ping = exec.scheduleAtFixedRate({ send(192, ByteArray(0)) }, 15, 15, TimeUnit.SECONDS)
            }
            3 -> { // PUBLISH
                if (body.size < 2) return
                var n = 2 + (((body[0].toInt() and 255) shl 8) + (body[1].toInt() and 255))
                if (n > body.size) return
                val topicName = String(body, 2, n - 2, Charsets.UTF_8)
                val qos = (header shr 1) and 3
                if (qos > 0) {
                    if (n + 2 > body.size) return
                    if (qos == 1) send(64, body.copyOfRange(n, n + 2))
                    n += 2
                }
                val payload = body.copyOfRange(n, body.size)
                runCatching { receive(topicName, payload, (header and 1) == 1) }
            }
        }
    }

    fun publish(sub: String, payload: ByteArray, retain: Boolean = false): Boolean {
        if (!connected) return false
        onLoop { send(if (retain) 51 else 50, str("$topic/$sub") + u16(next()) + payload) }
        return true
    }

    fun stop() {
        stopped = true
        onLoop {
            retry?.cancel(false)
            ping?.cancel(false)
            connectTimeout?.cancel(false)
            send(224, ByteArray(0))
            socket?.close(1000, "leave")
            socket = null
            connected = false
            exec.shutdown()
        }
    }
}
