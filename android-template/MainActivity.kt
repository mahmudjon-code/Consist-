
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
            val component = ComponentName(this, className)

            if (
                manager.getComponentEnabledSetting(component) ==
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            ) {
                return id
            }
        }

        // Default icon is enabled in AndroidManifest.xml.
        return "default"
    }

    private fun setAppIcon(iconId: String): String {
        return try {
            val manager = packageManager

            val selectedClass = aliases[iconId]
                ?: return "Invalid icon ID: $iconId"

            // Enable the selected icon.
            manager.setComponentEnabledSetting(
                ComponentName(this, selectedClass),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP
            )

            // Disable every other icon.
            for ((id, className) in aliases) {
                if (id == iconId) continue

                manager.setComponentEnabledSetting(
                    ComponentName(this, className),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }

            // Verify that exactly one launcher alias is enabled.
            val enabledIcons = aliases.filter { (_, className) ->
                manager.getComponentEnabledSetting(
                    ComponentName(this, className)
                ) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            }.keys

            if (
                enabledIcons.size == 1 &&
                enabledIcons.contains(iconId)
            ) {
                "OK"
            } else {
                "VERIFY_FAILED: ${enabledIcons.joinToString()}"
            }

        } catch (e: Exception) {
            Log.e("ConsistAppIcon", "Icon switching failed", e)
            "${e.javaClass.simpleName}: ${e.message}"
        }
    }
}
