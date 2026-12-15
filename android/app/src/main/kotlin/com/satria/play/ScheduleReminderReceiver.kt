package com.satria.play

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Manifest-registered receiver (exported=false) handling:
 * 1. Background schedule airing alarms scheduled via AlarmManager (fires even when app is closed).
 * 2. Fallback PiP notification dismissal when MainActivity is no longer alive.
 */
class ScheduleReminderReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_SCHEDULE_REMINDER = "com.omnifylabs.anime.app.ACTION_SCHEDULE_REMINDER"
        const val ACTION_PIP_DISMISS = "com.omnifylabs.anime.app.ACTION_PIP_DISMISS"
        const val EXTRA_NOTIF_ID = "notif_id"
        const val EXTRA_TITLE = "notif_title"
        const val EXTRA_BODY = "notif_body"
        const val EXTRA_SUB_TEXT = "notif_sub_text"
        const val EXTRA_ROUTE = "notif_route"
        private const val NOTIF_CHANNEL_ID = "omnime_episode_releases"
        private const val NOTIF_CHANNEL_NAME = "Rilis Episode & Jadwal SatriaPlay"
        private const val PIP_NOTIF_ID = 3099
        private const val OMNIME_BLUE = 0xFF0057FF.toInt()
    }

    override fun onReceive(context: Context, intent: Intent) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (intent.action == ACTION_PIP_DISMISS) {
            manager.cancel(PIP_NOTIF_ID)
            return
        }

        if (intent.action != ACTION_SCHEDULE_REMINDER) return

        val id = intent.getIntExtra(EXTRA_NOTIF_ID, 4001)
        val title = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() } ?: return
        val body = intent.getStringExtra(EXTRA_BODY)?.takeIf { it.isNotBlank() } ?: return
        val subText = intent.getStringExtra(EXTRA_SUB_TEXT) ?: "Jadwal Tayang"
        val route = intent.getStringExtra(EXTRA_ROUTE)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NOTIF_CHANNEL_ID,
                NOTIF_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                enableLights(true)
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("omnime_internal_token", MainActivity.internalIntentToken)
            if (!route.isNullOrBlank()) {
                putExtra("omnime_route", route)
            }
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentIntent = PendingIntent.getActivity(context, id, launchIntent, piFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, NOTIF_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_omnime)
            .setColor(OMNIME_BLUE)
            .setContentTitle(title)
            .setContentText(body)
            .setSubText(subText)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setShowWhen(true)
            .setContentIntent(contentIntent)

        manager.notify(id, builder.build())
    }
}
