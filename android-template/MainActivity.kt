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
        "default" to "$packageName.MainActivityDefault",
        "orbit" to "$packageName.MainActivityOrbit",
        "focus" to "$packageName.MainActivityFocus",
        "wave" to "$packageName.MainActivityWave",
        "spark" to "$packageName.MainActivitySpark",
        "mono" to "$packageName.MainActivityMono"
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
                        result.success(false)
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

    private fun setAppIcon(iconId: String): Boolean {
        return try {
            val manager = packageManager

            for ((id, className) in aliases) {
                val component = ComponentName(this, className)

                manager.setComponentEnabledSetting(
                    component,
                    if (id == iconId) {
                        PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    } else {
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                    },
                    PackageManager.DONT_KILL_APP
                )
            }

            true
        } catch (e: Exception) {
            Log.e("ConsistAppIcon", "Icon switching failed", e)

            Toast.makeText(
                this,
                "Ошибка смены иконки: ${e.message}",
                Toast.LENGTH_LONG
            ).show()

            false
        }
    }
}
