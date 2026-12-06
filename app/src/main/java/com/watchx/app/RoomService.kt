package com.watchx.app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.launch

/** Keeps the room (sync + voice call) alive while the app is in the background. */
class RoomService : Service() {
    private var job: Job? = null
    private var lastType = -1

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_MUTE -> Graph.call.toggleMute()
            ACTION_LEAVE -> { Graph.app.leaveRoom(); stopSelf(); return START_NOT_STICKY }
        }
        channel()
        show(Graph.room.state.value.name, Graph.call.state.value.joined, Graph.call.state.value.muted, Graph.room.state.value.peers.size)
        if (job == null) job = Graph.scope.launch {
            combine(Graph.room.state, Graph.call.state) { r, c -> r to c }.collect { (r, c) ->
                if (!r.active) { stop(); return@collect }
                show(r.name, c.joined, c.muted, r.peers.size)
            }
        }
        return START_NOT_STICKY
    }

    private fun stop() {
        job?.cancel(); job = null
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        job?.cancel()
        super.onDestroy()
    }

    private fun channel() {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL) == null) {
                nm.createNotificationChannel(NotificationChannel(CHANNEL, "Salas e chamadas", NotificationManager.IMPORTANCE_LOW).apply {
                    description = "Mantém a sala sincronizada e a chamada ativa."
                    setShowBadge(false)
                })
            }
        }
    }

    private fun show(name: String, inCall: Boolean, muted: Boolean, peers: Int) {
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        fun action(a: String, req: Int) = PendingIntent.getService(this, req, Intent(this, RoomService::class.java).setAction(a), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val b = NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(0xFF9C74FF.toInt())
            .setContentTitle(name)
            .setContentText(
                (if (peers == 0) "Só você por enquanto" else "${peers + 1} pessoas na sala") +
                    if (inCall) (if (muted) " · microfone desligado" else " · na chamada") else ""
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(if (inCall) NotificationCompat.CATEGORY_CALL else NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(open)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
        if (inCall) b.addAction(0, if (muted) "Ativar microfone" else "Silenciar", action(ACTION_MUTE, 1))
        b.addAction(0, "Sair da sala", action(ACTION_LEAVE, 2))
        val mic = inCall && ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        val type = if (Build.VERSION.SDK_INT >= 30) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK or (if (mic) ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE else 0)
        } else 0
        if (type != lastType || true) {
            runCatching { ServiceCompat.startForeground(this, NOTIF_ID, b.build(), type) }
                .onFailure { runCatching { ServiceCompat.startForeground(this, NOTIF_ID, b.build(), if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK else 0) } }
            lastType = type
        }
    }

    companion object {
        private const val CHANNEL = "room"
        private const val NOTIF_ID = 42
        const val ACTION_MUTE = "com.watchx.app.MUTE"
        const val ACTION_LEAVE = "com.watchx.app.LEAVE"

        fun start(ctx: Context) {
            runCatching { ContextCompat.startForegroundService(ctx, Intent(ctx, RoomService::class.java)) }
        }
    }
}
