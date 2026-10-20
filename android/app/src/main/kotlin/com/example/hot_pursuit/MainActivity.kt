package com.example.hot_pursuit

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "geolocator_channel_01",
                "Manhunt location sharing",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows when Manhunt is sharing your location during a game"
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
        super.onCreate(savedInstanceState)
    }
}
