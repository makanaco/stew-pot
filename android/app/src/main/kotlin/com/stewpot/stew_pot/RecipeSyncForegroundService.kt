package com.stewpot.stew_pot

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Android Foreground Service (type: dataSync) with a bounded partial wake lock
 * that keeps Stew Pot's recipe sync running smoothly even when the user switches
 * to other apps.
 */
class RecipeSyncForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "stew_pot_recipe_sync"
        const val NOTIFICATION_ID = 4042

        const val ACTION_START_OR_UPDATE = "com.stewpot.stew_pot.SYNC_UPDATE"
        const val ACTION_STOP = "com.stewpot.stew_pot.SYNC_STOP"

        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT = "text"
        const val EXTRA_PROGRESS = "progress"
        const val EXTRA_MAX = "max"

        private const val WAKE_LOCK_TIMEOUT_MS = 25 * 60 * 1000L

        @Volatile
        private var isRunning: Boolean = false

        fun startOrUpdate(
            context: Context,
            title: String,
            text: String,
            progress: Int,
            max: Int,
        ) {
            // If the foreground service is already active, update the notification
            // directly instead of calling startForegroundService() repeatedly while
            // backgrounded (which Android 12+ can restrict).
            if (isRunning) {
                try {
                    val manager = context.getSystemService(NotificationManager::class.java)
                    if (manager != null) {
                        ensureChannel(context)
                        manager.notify(
                            NOTIFICATION_ID,
                            buildNotification(context, title, text, progress, max),
                        )
                        return
                    }
                } catch (_: Exception) {
                }
            }

            val intent = Intent(context, RecipeSyncForegroundService::class.java).apply {
                action = ACTION_START_OR_UPDATE
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_TEXT, text)
                putExtra(EXTRA_PROGRESS, progress)
                putExtra(EXTRA_MAX, max)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (_: Exception) {
                // On Android 12+ if background start is restricted, keep syncing gracefully in-process.
            }
        }

        fun stop(context: Context) {
            isRunning = false
            try {
                context.stopService(Intent(context, RecipeSyncForegroundService::class.java))
            } catch (_: Exception) {
            }
        }

        private fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(NotificationManager::class.java) ?: return
                if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "Recipe Sync",
                        NotificationManager.IMPORTANCE_LOW,
                    ).apply {
                        description = "Keeps recipe updates running while you use other apps."
                        setShowBadge(false)
                    }
                    manager.createNotificationChannel(channel)
                }
            }
        }

        private fun buildNotification(
            context: Context,
            title: String,
            text: String,
            progress: Int,
            max: Int,
        ): Notification {
            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val contentIntent = launchIntent?.let {
                PendingIntent.getActivity(context, 0, it, pendingFlags)
            }

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }

            builder
                .setContentTitle(title)
                .setContentText(text)
                .setSmallIcon(android.R.drawable.stat_sys_download)
                .setOngoing(true)
                .setOnlyAlertOnce(true)

            if (contentIntent != null) {
                builder.setContentIntent(contentIntent)
            }
            if (max > 0) {
                builder.setProgress(max, progress.coerceIn(0, max), false)
            } else {
                builder.setProgress(0, 0, true)
            }
            return builder.build()
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            releaseWakeLock()
            isRunning = false
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Updating Recipes"
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: "Adding new recipes in the background..."
        val progress = intent?.getIntExtra(EXTRA_PROGRESS, 0) ?: 0
        val max = intent?.getIntExtra(EXTRA_MAX, 0) ?: 0

        acquireWakeLock()
        val notification = buildNotification(this, title, text, progress, max)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            isRunning = true
        } catch (_: Exception) {
            isRunning = false
        }

        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        releaseWakeLock()
        isRunning = false
        stopForegroundCompat()
        stopSelf()
    }

    override fun onDestroy() {
        releaseWakeLock()
        isRunning = false
        stopForegroundCompat()
        super.onDestroy()
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == true) return
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "StewPot:RecipeSyncWakeLock",
            ).apply {
                setReferenceCounted(false)
                acquire(WAKE_LOCK_TIMEOUT_MS)
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        } finally {
            wakeLock = null
        }
    }

    private fun stopForegroundCompat() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
    }
}
