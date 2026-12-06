package com.watchx.app.cast

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.watchx.app.Graph
import com.watchx.app.MainActivity
import com.watchx.app.R

/** Keeps the local stream server (torrent, proxy) alive while a TV or another app is playing. */
class CastService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            Graph.cast.disconnect()
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL) == null) {
                nm.createNotificationChannel(NotificationChannel(CHANNEL, "Transmissão", NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) })
            }
        }
        val handoff = intent?.getBooleanExtra("handoff", false) == true
        val device = Graph.cast.conn.value.device?.name
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getService(this, 1, Intent(this, CastService::class.java).setAction(ACTION_STOP), PendingIntent.FLAG_IMMUTABLE)
        val n = NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(0xFF9C74FF.toInt())
            .setContentTitle(if (device != null && !handoff) "Transmitindo para $device" else "Enviando vídeo para outro app")
            .setContentText(Graph.player.ui.value.selection?.media?.name ?: "WatchX")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
            .addAction(0, "Parar", stop)
            .build()
        val type = if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK else 0
        runCatching { ServiceCompat.startForeground(this, NOTIF_ID, n, type) }
        return START_NOT_STICKY
    }

    companion object {
        private const val CHANNEL = "cast"
        private const val NOTIF_ID = 43
        private const val ACTION_STOP = "com.watchx.app.CAST_STOP"

        fun start(ctx: Context, handoff: Boolean = false) {
            runCatching { ContextCompat.startForegroundService(ctx, Intent(ctx, CastService::class.java).putExtra("handoff", handoff)) }
        }

        fun stop(ctx: Context) {
            runCatching { ctx.stopService(Intent(ctx, CastService::class.java)) }
        }
    }
}
