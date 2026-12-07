package com.mahmudjon.consist

import android.content.ComponentName
import android.content.pm.PackageManager
import android.util.Log
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.mahmudjon.consist/app_icon"

    private val aliases = mapOf(
        "default" to "com.mahmudjon.consist.MainActivityDefault",
        "orbit" to "com.mahmudjon.consist.MainActivityOrbit",
        "focus" to "com.mahmudjon.consist.MainActivityFocus",
        "wave" to "com.mahmudjon.consist.MainActivityWave",
        "spark" to "com.mahmudjon.consist.MainActivitySpark",
        "mono" to "com.mahmudjon.consist.MainActivityMono"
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

            if (manager.getComponentEnabledSetting(component) ==
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            ) {
                return id
            }
        }

        return "default"
    }

    private fun setAppIcon(iconId: String): String {
        return try {
            val manager = packageManager
            val selectedClass = aliases[iconId]
                ?: return "Invalid icon ID: $iconId"

            // 1. Сначала включаем новую иконку.
            manager.setComponentEnabledSetting(
                ComponentName(this, selectedClass),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP
            )

            // 2. Затем отключаем остальные иконки.
            for ((id, className) in aliases) {
                if (id == iconId) continue

                manager.setComponentEnabledSetting(
                    ComponentName(this, className),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }

            // 3. Проверяем результат.
            val enabledIcons = aliases.filter { (_, className) ->
                manager.getComponentEnabledSetting(
                    ComponentName(this, className)
                ) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            }.keys

            if (enabledIcons.size == 1 && enabledIcons.contains(iconId)) {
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
