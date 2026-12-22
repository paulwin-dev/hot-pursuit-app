# Manhunt (Flutter)

    flutter create . --project-name manhunt   # generates android/ ios/ folders (keeps lib/ + pubspec)
    flutter pub get
    flutter run

Server URL: `kApiUrl` in `lib/theme.dart`. For local testing, run with
`--dart-define=API_URL=http://localhost:3000`.

## Platform setup
**Android** `android/app/src/main/AndroidManifest.xml` (inside <manifest>):

    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>

During a game, Android asks for notification permission and displays an ongoing
location-sharing notification. Location reveals trigger a vibrating
notification. On Android 8 and later, notification channels are controlled by
system settings. If notifications are muted, enable **Location reveals**,
**Circle and powerups** and
**Manhunt location sharing** in the app's notification settings; Android does
not let apps silently change a channel's visibility.

**iOS** `ios/Runner/Info.plist`:

    <key>NSLocationWhenInUseUsageDescription</key><string>Share your position during a game.</string>
    <key>NSLocationAlwaysAndWhenInUseUsageDescription</key><string>Share your position during a game.</string>
    <key>UIBackgroundModes</key><array><string>location</string></array>

iOS asks for notification permission when a game starts. Reveal alerts use the
device's notification sound and vibration settings.