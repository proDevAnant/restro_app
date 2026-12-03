package com.restro.restro_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentResolver
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * - Creates the notification channels used by push messages:
 *     "orders_loud" (custom loud sound, for owners & delivery partners) and "updates" (normal).
 * - "restro/alarm" method channel: plays the order alert in a loop until stopped (owner app).
 */
class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createChannels()
    }

    private fun soundUri(): Uri = Uri.parse(ContentResolver.SCHEME_ANDROID_RESOURCE + "://" + packageName + "/" + R.raw.order_alert)

    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NotificationManager::class.java) ?: return
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val loud = NotificationChannel("orders_loud", "New orders (loud)", NotificationManager.IMPORTANCE_HIGH)
        loud.description = "Loud alert for new orders and delivery jobs"
        loud.setSound(soundUri(), attrs)
        loud.enableVibration(true)
        loud.vibrationPattern = longArrayOf(0, 600, 300, 600, 300, 600)
        val updates = NotificationChannel("updates", "Order updates", NotificationManager.IMPORTANCE_HIGH)
        updates.description = "Order status updates"
        nm.createNotificationChannel(loud)
        nm.createNotificationChannel(updates)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "restro/alarm").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> { startAlarm(); result.success(true) }
                "stop" -> { stopAlarm(); result.success(true) }
                else -> result.notImplemented()
            }
        }
    }

    private fun startAlarm() {
        if (player != null) return
        try {
            val p = MediaPlayer()
            p.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            p.setDataSource(this, soundUri())
            p.isLooping = true
            p.prepare()
            p.start()
            player = p
        } catch (e: Exception) {
            player = null
        }
    }

    private fun stopAlarm() {
        val p = player ?: return
        try {
            if (p.isPlaying) p.stop()
        } catch (e: Exception) {
        }
        p.release()
        player = null
    }

    override fun onDestroy() {
        stopAlarm()
        super.onDestroy()
    }
}
