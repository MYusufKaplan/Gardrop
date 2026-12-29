package app.ruella.mobile

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

class MorningReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val hour = intent.getIntExtra(EXTRA_HOUR, 8)
        val minute = intent.getIntExtra(EXTRA_MINUTE, 0)

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Sabah Kombin Hatırlatıcısı",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Her sabah günün havasına göre hazır kombin hatırlatması"
            }
            nm.createNotificationChannel(channel)
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            1002,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Günaydın — Ruella")
            .setContentText("Bugünün havasına göre 3 hazır kombinin atölyede bekliyor")
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .build()

        nm.notify(NOTIFICATION_ID, notification)

        // Schedule next day cleanly without exact-alarm permission
        scheduleNext(context, hour, minute, forceTomorrow = true)
    }

    companion object {
        const val CHANNEL_ID = "ruella_morning_looks"
        const val NOTIFICATION_ID = 8041
        const val REQUEST_CODE = 8042
        const val EXTRA_HOUR = "hour"
        const val EXTRA_MINUTE = "minute"

        fun scheduleNext(
            context: Context,
            hour: Int,
            minute: Int,
            forceTomorrow: Boolean = false,
        ) {
            val cal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (forceTomorrow || cal.timeInMillis <= System.currentTimeMillis()) {
                cal.add(Calendar.DAY_OF_YEAR, 1)
            }

            val intent = Intent(context, MorningReminderReceiver::class.java).apply {
                putExtra(EXTRA_HOUR, hour)
                putExtra(EXTRA_MINUTE, minute)
            }
            val pending = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.setWindow(
                AlarmManager.RTC_WAKEUP,
                cal.timeInMillis,
                15L * 60L * 1000L,
                pending,
            )
        }

        fun cancel(context: Context) {
            val intent = Intent(context, MorningReminderReceiver::class.java)
            val pending = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(pending)
        }
    }
}
