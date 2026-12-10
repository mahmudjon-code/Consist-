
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

            // Disable every alias first, then enable exactly one selected alias.
            // Use the same API on every supported Android version; this avoids
            // API-specific batch behavior and keeps the Flutter process alive.
            for ((_, className) in aliases) {
                manager.setComponentEnabledSetting(
                    ComponentName(this, className),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }

            val selectedComponent = ComponentName(
                this,
                aliases.getValue(iconId)
            )

            manager.setComponentEnabledSetting(
                selectedComponent,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP
            )

            // Confirm Android can resolve the selected alias icon itself.
            manager.getActivityIcon(selectedComponent)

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
