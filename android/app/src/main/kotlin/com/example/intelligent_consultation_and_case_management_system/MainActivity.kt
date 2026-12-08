package com.example.intelligent_consultation_and_case_management_system

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaScannerConnection
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val SOUND_CHANNEL_NAME = "com.uniconsult/sound"
        private const val FILES_CHANNEL_NAME = "com.uniconsult/files"
        private const val NOTIF_CHANNEL_ID = "uniconsult_alerts_v2"
        private const val LEGACY_CHANNEL_ID = "high_importance_channel"
        private const val REQ_POST_NOTIFICATIONS = 1001
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
        requestNotificationPermissionIfNeeded()
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_POST_NOTIFICATIONS)
            }
        }
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttributes = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .build()

            val vibrationPattern = longArrayOf(0, 250, 150, 250)

            val v2Channel = NotificationChannel(
                NOTIF_CHANNEL_ID,
                "Consultation & Message Alerts",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "High-priority alerts with sound and heads-up banner for consultations, cases, and chat messages."
                enableVibration(true)
                setVibrationPattern(vibrationPattern)
                enableLights(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(soundUri, audioAttributes)
            }
            manager.createNotificationChannel(v2Channel)

            // Keep legacy channel ID registered too for backward compatibility
            val legacyChannel = NotificationChannel(
                LEGACY_CHANNEL_ID,
                "General Alerts",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Consultation and message notifications."
                enableVibration(true)
                setVibrationPattern(vibrationPattern)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(soundUri, audioAttributes)
            }
            manager.createNotificationChannel(legacyChannel)
        }
    }

    private fun playSystemNotificationSound() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val ringtone = RingtoneManager.getRingtone(applicationContext, uri)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                ringtone?.audioAttributes = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .build()
            }
            ringtone?.play()
        } catch (_: Exception) {
        }
    }

    private fun postSystemNotification(notifId: Int, title: String, body: String) {
        createNotificationChannels()
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(this, notifId, launchIntent, pendingFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(applicationContext, NOTIF_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(applicationContext)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        val notification = builder
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(title.ifBlank { "UniConsult Alert" })
            .setContentText(body.ifBlank { "You have a new notification." })
            .setStyle(Notification.BigTextStyle().bigText(body.ifBlank { "You have a new notification." }))
            .setAutoCancel(true)
            .setShowWhen(true)
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(pendingIntent)
            .build()

        // Check permission on Android 13+; if denied, fall back to playing sound directly
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestNotificationPermissionIfNeeded()
            playSystemNotificationSound()
            return
        }

        manager.notify(notifId, notification)
    }

    private fun saveFileToPublicDownloads(bytes: ByteArray, fileName: String, mimeType: String): String {
        val safeName = fileName.replace(Regex("[\\\\/:*?\"<>|]"), "_").ifBlank { "attachment" }
        val safeMime = mimeType.ifBlank { "application/octet-stream" }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val contentValues = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, safeName)
                put(MediaStore.MediaColumns.MIME_TYPE, safeMime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                ?: throw Exception("Failed to create MediaStore download entry")
            try {
                resolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                    out.flush()
                } ?: throw Exception("Failed to open MediaStore output stream")

                val doneValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, doneValues, null, null)
                return "Downloads/$safeName"
            } catch (e: Exception) {
                try {
                    resolver.delete(uri, null, null)
                } catch (_: Exception) {
                }
                throw e
            }
        } else {
            @Suppress("DEPRECATION")
            val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            if (!downloadsDir.exists()) {
                downloadsDir.mkdirs()
            }
            var target = File(downloadsDir, safeName)
            var counter = 1
            val dotIdx = safeName.lastIndexOf('.')
            val baseName = if (dotIdx > 0) safeName.substring(0, dotIdx) else safeName
            val ext = if (dotIdx > 0) safeName.substring(dotIdx) else ""
            while (target.exists()) {
                target = File(downloadsDir, "${baseName}_$counter$ext")
                counter++
            }
            FileOutputStream(target).use { out ->
                out.write(bytes)
                out.flush()
            }
            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(target.absolutePath),
                arrayOf(safeMime),
                null
            )
            return target.absolutePath
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFileToDownloads" -> {
                        try {
                            val bytes = call.argument<ByteArray>("bytes")
                            val fileName = call.argument<String>("fileName") ?: "attachment"
                            val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                            if (bytes == null || bytes.isEmpty()) {
                                result.error("INVALID_ARGS", "Empty file bytes", null)
                                return@setMethodCallHandler
                            }
                            val savedPath = saveFileToPublicDownloads(bytes, fileName, mimeType)
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SOUND_CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playNotificationSound" -> {
                        playSystemNotificationSound()
                        result.success(true)
                    }
                    "showSystemNotification" -> {
                        try {
                            val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 100000).toInt()
                            val title = call.argument<String>("title") ?: "UniConsult"
                            val body = call.argument<String>("body") ?: "You have a new notification."
                            postSystemNotification(id, title, body)
                            result.success(true)
                        } catch (e: Exception) {
                            playSystemNotificationSound()
                            result.error("NOTIF_ERROR", e.message, null)
                        }
                    }
                    "requestNotificationPermission" -> {
                        requestNotificationPermissionIfNeeded()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
