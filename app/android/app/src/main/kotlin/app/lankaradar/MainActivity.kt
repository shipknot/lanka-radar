package app.lankaradar

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        askForFullRefreshRate()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The app opens its own pages in Android's settings.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.lankaradar/settings")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "app" -> {
                        open(appInfo())
                        result.success(null)
                    }
                    "notifications" -> {
                        open(notificationSettings())
                        result.success(null)
                    }
                    "alarms" -> {
                        open(alarmSettings())
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Flutter doesn't ask for the screen's full speed, and many phones with a
    // faster screen then keep the app at 60 frames a second, so scrolling looks
    // uneven next to other apps. The screen's size stays as it is; Android
    // still slows it down to save battery.
    private fun askForFullRefreshRate() {
        val screen = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }
        val now = screen?.mode ?: return
        val fastest = screen.supportedModes
            .filter { it.physicalWidth == now.physicalWidth && it.physicalHeight == now.physicalHeight }
            .maxByOrNull { it.refreshRate } ?: return
        window.attributes = window.attributes.apply { preferredDisplayModeId = fastest.modeId }
    }

    private fun appInfo() =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))

    private fun notificationSettings() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            appInfo()
        }

    // Alarms & reminders, from Android 12; before it exact alarms need no page.
    private fun alarmSettings() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.fromParts("package", packageName, null))
        } else {
            appInfo()
        }

    // Some phones lack a settings page; app info is always there.
    private fun open(intent: Intent) {
        try {
            startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            startActivity(appInfo())
        }
    }
}
