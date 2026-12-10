
package com.mahmudjon.consist

import android.content.ComponentName
import android.content.pm.PackageManager
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.mahmudjon.consist/app_icon"

    private val aliases = linkedMapOf(
        "default" to "com.mahmudjon.consist.MainActivityDefault",
        "orbit" to "com.mahmudjon.consist.MainActivityOrbit",
        "focus" to "com.mahmudjon.consist.MainActivityFocus",
        "wave" to "com.mahmudjon.consist.MainActivityWave",
        "spark" to "com.mahmudjon.consist.MainActivitySpark",
        "mono" to "com.mahmudjon.consist.MainActivityMono",
        "aura" to "com.mahmudjon.consist.MainActivityAura",
        "cube" to "com.mahmudjon.consist.MainActivityCube",
        "lunar" to "com.mahmudjon.consist.MainActivityLunar",
        "helix" to "com.mahmudjon.consist.MainActivityHelix",
        "nova" to "com.mahmudjon.consist.MainActivityNova",
        "eclipse" to "com.mahmudjon.consist.MainActivityEclipse",
        "flow" to "com.mahmudjon.consist.MainActivityFlow"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->

            when (call.method) {
                "getCurrentIcon" -> {
                    result.success(getCurrentIcon())
                }

                "setAppIcon" -> {
                    val iconId = call.argument<String>("iconId")

                    if (iconId == null || !aliases.containsKey(iconId)) {
                        result.success("Invalid iconId")
                    } else {
                        result.success(setAppIcon(iconId))
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun getCurrentIcon(): String {
        val manager = packageManager

        for ((id, className) in aliases) {
            val state = manager.getComponentEnabledSetting(
                ComponentName(this, className)
            )

            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return id
            }
        }

        return "default"
    }

    private fun setAppIcon(iconId: String): String {
        return try {
            val manager = packageManager

            if (!aliases.containsKey(iconId)) {
                return "Invalid icon ID: $iconId"
            }

            // Apply all launcher-alias states together on Android 13+.
            // This avoids a moment where the package has zero or two launchers.
            if (android.os.Build.VERSION.SDK_INT >= 33) {
                val settings = aliases.map { (id, className) ->
                    PackageManager.ComponentEnabledSetting(
                        ComponentName(this, className),
                        if (id == iconId) {
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                        } else {
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        },
                        PackageManager.DONT_KILL_APP
                    )
                }

                manager.setComponentEnabledSettings(settings)
            } else {
                // Older Android versions do not support the atomic batch API.
                // Keep the app process alive while switching launcher aliases.
                for ((id, className) in aliases) {
                    manager.setComponentEnabledSetting(
                        ComponentName(this, className),
                        if (id == iconId) {
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                        } else {
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        },
                        PackageManager.DONT_KILL_APP
                    )
                }
            }

            // Verify the actual enabled launcher activity, not just the
            // stored component setting.
            val launchIntent = android.content.Intent(
                android.content.Intent.ACTION_MAIN
            ).apply {
                addCategory(android.content.Intent.CATEGORY_LAUNCHER)
                setPackage(packageName)
            }

            val launcherActivities = manager
                .queryIntentActivities(launchIntent, 0)
                .mapNotNull { it.activityInfo?.name }
                .toSet()

            val expectedClass = aliases[iconId]
                ?: return "Invalid icon ID: $iconId"

            if (
                launcherActivities.size == 1 &&
                launcherActivities.contains(expectedClass)
            ) {
                "OK"
            } else {
                "LAUNCHER_VERIFY_FAILED: ${launcherActivities.joinToString()}"
            }
        } catch (e: Exception) {
            Log.e("ConsistAppIcon", "Icon switching failed", e)
            "${e.javaClass.simpleName}: ${e.message}"
        }
    }
}
}
