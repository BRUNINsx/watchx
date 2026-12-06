package com.watchx.app.torrent

import android.content.Context
import android.net.Uri
import androidx.media3.common.C
import androidx.media3.datasource.BaseDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import com.watchx.app.core.UserError
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext
import org.libtorrent4j.Priority
import org.libtorrent4j.SessionManager
import org.libtorrent4j.SessionParams
import org.libtorrent4j.SettingsPack
import org.libtorrent4j.TorrentFlags
import org.libtorrent4j.TorrentHandle
import org.libtorrent4j.TorrentInfo
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.net.URLEncoder
import java.util.concurrent.ConcurrentHashMap

data class TorrentStats(
    val name: String = "",
    val progress: Float = 0f,
    val downloadRate: Long = 0,
    val peers: Int = 0,
    val seeds: Int = 0,
    val phase: String = "",
)

class TorrentFile(
    val handle: TorrentHandle,
    val info: TorrentInfo,
    val index: Int,
    val file: File,
    val size: Long,
    val name: String,
) {
    private val fs = info.files()
    val offset: Long = fs.fileOffset(index)
    val pieceLength: Int = info.pieceLength()
    val firstPiece = fs.pieceIndexAtFile(index)
    val lastPiece = fs.lastPieceIndexAtFile(index)
    fun pieceAt(pos: Long) = ((offset + pos) / pieceLength).toInt().coerceIn(firstPiece, lastPiece)
    fun pieceEnd(piece: Int): Long = ((piece + 1L) * pieceLength - offset).coerceAtMost(size)
}

/**
 * Built-in BitTorrent streaming (libtorrent): sequential download of the chosen file with
 * deadlines on the pieces the player is about to read, exposed to ExoPlayer as a DataSource.
 */
class TorrentEngine(context: Context) {
    private val dir = File(context.cacheDir, "torrents").apply { mkdirs() }
    private val session = SessionManager(false)
    private val open = ConcurrentHashMap<String, TorrentFile>()
    val stats = MutableStateFlow(TorrentStats())

    private val defaultTrackers = listOf(
        "udp://tracker.opentrackr.org:1337/announce",
        "udp://open.demonii.com:1337/announce",
        "udp://open.stealth.si:80/announce",
        "udp://tracker.torrent.eu.org:451/announce",
        "udp://exodus.desync.com:6969/announce",
        "udp://tracker.openbittorrent.com:6969/announce",
        "udp://explodie.org:6969/announce",
        "udp://tracker.tiny-vps.com:6969/announce",
    )

    private fun ensureStarted() {
        if (session.isRunning) return
        val sp = SettingsPack()
            .connectionsLimit(200)
            .activeDownloads(4)
            .seedingOutgoingConnections(false)
        session.start(SessionParams(sp))
        session.startDht()
    }

    fun get(key: String): TorrentFile? = open[key]

    suspend fun open(infoHash: String, fileIdx: Int?, trackers: List<String>, filename: String?): TorrentFile = withContext(Dispatchers.IO) {
        val hash = infoHash.lowercase()
        val key = "$hash/${fileIdx ?: -1}"
        open[key]?.let { return@withContext it }
        stats.value = TorrentStats(phase = "Procurando pares…")
        ensureStarted()
        closeAll(except = hash)
        val magnet = buildString {
            append("magnet:?xt=urn:btih:").append(hash)
            (trackers + defaultTrackers).distinct().forEach { append("&tr=").append(URLEncoder.encode(it, "UTF-8")) }
        }
        val existing = session.find(org.libtorrent4j.Sha1Hash.parseHex(hash))
        val ti = existing?.takeIf { it.isValid }?.torrentFile()
            ?: session.fetchMagnet(magnet, 90, dir)?.let { TorrentInfo(it) }
            ?: throw UserError("Não encontramos pares para este torrent. Tente outra fonte.")
        val fs = ti.files()
        val video = Regex("\\.(mkv|mp4|m4v|avi|webm|mov|ts|m2ts|wmv|flv|mpg|mpeg)$", RegexOption.IGNORE_CASE)
        val idx = when {
            fileIdx != null && fileIdx in 0 until fs.numFiles() -> fileIdx
            filename != null -> (0 until fs.numFiles()).firstOrNull { fs.fileName(it) == filename }
            else -> null
        } ?: (0 until fs.numFiles()).filter { video.containsMatchIn(fs.fileName(it)) }.maxByOrNull { fs.fileSize(it) }
            ?: (0 until fs.numFiles()).maxByOrNull { fs.fileSize(it) }
            ?: throw UserError("Torrent sem arquivos de vídeo.")
        val priorities = Priority.array(Priority.IGNORE, fs.numFiles()).also { it[idx] = Priority.DEFAULT }
        if (existing == null || !existing.isValid) {
            session.download(ti, dir, null, priorities, null, TorrentFlags.SEQUENTIAL_DOWNLOAD)
        }
        val th = session.find(ti.infoHash()) ?: throw UserError("Não foi possível iniciar o torrent.")
        th.prioritizeFiles(priorities)
        th.setFlags(TorrentFlags.SEQUENTIAL_DOWNLOAD)
        th.resume()
        val tf = TorrentFile(th, ti, idx, File(fs.filePath(idx, dir.absolutePath)), fs.fileSize(idx), fs.fileName(idx))
        // Containers often keep their index at the end of the file: fetch it early.
        for (p in tf.firstPiece..minOf(tf.firstPiece + 4, tf.lastPiece)) th.setPieceDeadline(p, 500 + (p - tf.firstPiece) * 200)
        th.setPieceDeadline(tf.lastPiece, 1500)
        open[key] = tf
        stats.value = TorrentStats(name = tf.name, phase = "Conectando…")
        tf
    }

    fun refreshStats() {
        val tf = open.values.firstOrNull() ?: return
        runCatching {
            val st = tf.handle.status()
            stats.value = TorrentStats(
                name = tf.name, progress = st.progress(), downloadRate = st.downloadRate().toLong(),
                peers = st.numPeers(), seeds = st.numSeeds(), phase = if (st.numPeers() == 0) "Procurando pares…" else "",
            )
        }
    }

    fun closeAll(except: String? = null) {
        open.entries.removeIf { (k, tf) ->
            if (except != null && k.startsWith(except)) false
            else { runCatching { session.remove(tf.handle) }; true }
        }
        if (except == null) runCatching { dir.listFiles()?.forEach { it.deleteRecursively() } }
    }

    fun uri(tf: TorrentFile): Uri = Uri.parse("torrent://" + tf.handle.infoHash().toHex() + "/" + tf.index + "/" + Uri.encode(tf.name))

    fun dataSourceFactory(): DataSource.Factory = DataSource.Factory { TorrentDataSource(this) }

    internal fun find(uri: Uri): TorrentFile? {
        val hash = uri.host ?: return null
        val idx = uri.pathSegments.firstOrNull()?.toIntOrNull() ?: return null
        return open.values.firstOrNull { it.index == idx && it.handle.infoHash().toHex().equals(hash, true) }
    }
}

/** Reads the torrent file from disk, waiting (with deadlines) for pieces that are not there yet. */
class TorrentDataSource(private val engine: TorrentEngine) : BaseDataSource(true) {
    private var tf: TorrentFile? = null
    private var raf: RandomAccessFile? = null
    private var uri: Uri? = null
    private var pos = 0L
    private var remaining = 0L
    private var deadlinePiece = -1
    @Volatile private var closed = false

    override fun open(dataSpec: DataSpec): Long {
        closed = false
        uri = dataSpec.uri
        val f = engine.find(dataSpec.uri) ?: throw IOException("Torrent não está aberto")
        tf = f
        transferInitializing(dataSpec)
        pos = dataSpec.position
        if (pos > f.size) throw IOException("Posição além do fim do arquivo")
        remaining = if (dataSpec.length != C.LENGTH_UNSET.toLong()) dataSpec.length else f.size - pos
        prioritize(f, f.pieceAt(pos))
        transferStarted(dataSpec)
        return remaining
    }

    private fun prioritize(f: TorrentFile, piece: Int) {
        if (piece == deadlinePiece) return
        deadlinePiece = piece
        val window = maxOf(8, (24L * 1024 * 1024 / f.pieceLength).toInt())
        for (i in 0 until window) {
            val p = piece + i
            if (p > f.lastPiece) break
            if (!f.handle.havePiece(p)) f.handle.setPieceDeadline(p, 300 + i * 150)
        }
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (length == 0) return 0
        if (remaining == 0L) return C.RESULT_END_OF_INPUT
        val f = tf ?: throw IOException("fechado")
        val piece = f.pieceAt(pos)
        prioritize(f, piece)
        var waited = 0L
        while (!f.handle.havePiece(piece)) {
            if (closed) throw IOException("fechado")
            Thread.sleep(40)
            waited += 40
            if (waited % 4000 == 0L) { deadlinePiece = -1; prioritize(f, piece); engine.refreshStats() }
            if (waited > 180_000) throw IOException("O torrent parou de baixar. Sem pares suficientes.")
        }
        val r = raf ?: RandomAccessFile(f.file, "r").also { raf = it }
        val max = minOf(length.toLong(), remaining, f.pieceEnd(piece) - pos).toInt().coerceAtLeast(1)
        r.seek(pos)
        val n = r.read(buffer, offset, max)
        if (n <= 0) throw IOException("Falha ao ler o arquivo do torrent")
        pos += n
        remaining -= n
        bytesTransferred(n)
        return n
    }

    override fun getUri(): Uri? = uri

    override fun close() {
        closed = true
        runCatching { raf?.close() }
        raf = null
        if (tf != null) { tf = null; transferEnded() }
    }
}
