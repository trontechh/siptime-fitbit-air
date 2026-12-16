package app.siptime.siptime_air

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import dev.airpulse.fitbit_air.FitbitAir
import dev.airpulse.fitbit_air.FitbitAirException
import dev.airpulse.fitbit_air.awaitTap
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import kotlinx.coroutines.*

internal fun Context.prefs() = getSharedPreferences("siptime.air", Context.MODE_PRIVATE)
internal fun Context.exact() = Build.VERSION.SDK_INT < 31 ||
    getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

internal suspend fun pulse(context: Context): String = withContext(Dispatchers.Main) {
    if (!FitbitAir.hasPermissions(context)) return@withContext "BLUETOOTH_PERMISSION"
    val air = FitbitAir(context)
    try {
        // No strength override. The transport reads the original strength, sends
        // the combined preview, then checks that the original value survived.
        val reply = air.awaitTap()
        if (reply.verified && !reply.changed) "accepted" else "HAPTIC_UNCONFIRMED"
    } catch (failure: FitbitAirException) {
        failure.code
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        "UNAVAILABLE"
    } catch (_: LinkageError) {
        "NATIVE_UNAVAILABLE"
    } finally {
        air.close()
    }
}

class SiptimeAirPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener {
    private lateinit var context: Context
    private lateinit var channel: MethodChannel
    private var binding: ActivityPluginBinding? = null
    private var waiting: (() -> Unit)? = null
    private val scope = MainScope()
    private val logChange = android.content.SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == "log") channel.invokeMethod("logChanged", null)
    }

    override fun onAttachedToEngine(engine: FlutterPlugin.FlutterPluginBinding) {
        context = engine.applicationContext
        channel = MethodChannel(engine.binaryMessenger, "app.siptime/air")
        channel.setMethodCallHandler(this)
        context.prefs().registerOnSharedPreferenceChangeListener(logChange)
    }
    override fun onDetachedFromEngine(engine: FlutterPlugin.FlutterPluginBinding) {
        context.prefs().unregisterOnSharedPreferenceChangeListener(logChange)
        channel.setMethodCallHandler(null)
        scope.cancel()
    }
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addRequestPermissionsResultListener(this)
    }
    override fun onDetachedFromActivityForConfigChanges() {
        binding?.removeRequestPermissionsResultListener(this)
        binding = null
    }
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)
    override fun onDetachedFromActivity() {
        onDetachedFromActivityForConfigChanges()
        waiting = null
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, grants: IntArray): Boolean {
        if (code != 5814) return false
        val callback = waiting
        waiting = null
        callback?.invoke()
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val host = binding?.activity ?: return result.error("NO_ACTIVITY", "Reopen Siptime.", null)
        if (waiting != null) return result.error("BUSY", "Finish the permission request first.", null)
        val prefs = context.prefs()
        try {
            when (call.method) {
                "status" -> {
                    if (call.argument<Boolean>("repair") == true) Timers.arm(context)
                    result.success(mapOf(
                        "plan" to prefs.getString("plan", null),
                        "log" to prefs.getString("log", null),
                        "exact" to context.exact(),
                        "notifications" to context.getSystemService(NotificationManager::class.java).areNotificationsEnabled(),
                        "bluetooth" to FitbitAir.hasPermissions(context),
                        "last" to prefs.getString("last", null),
                        "at" to prefs.getLong("at", 0L)
                    ))
                }
                "log" -> {
                    if (call.argument<String>("previous") != prefs.getString("log", null)) {
                        return result.error("STALE", "Drink history has changed. Check the latest total.", null)
                    }
                    val json = requireNotNull(call.argument<String>("log"))
                    check(prefs.edit().putString("log", json).commit())
                    WaterPrompt.dismiss(context)
                    Timers.arm(context)
                    result.success(null)
                }
                "settings", "exact" -> {
                    val action = if (call.method == "exact" && Build.VERSION.SDK_INT >= 31)
                        Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM else Settings.ACTION_APPLICATION_DETAILS_SETTINGS
                    host.startActivity(Intent(action, Uri.parse("package:" + context.packageName)))
                    result.success(null)
                }
                "save", "test" -> {
                    val test = call.method == "test"
                    val enabled = test || call.argument<Boolean>("enabled") == true
                    val wrist = call.argument<Boolean>("wrist") == true
                    val permissions = mutableListOf<String>()
                    if (enabled && wrist) permissions.addAll(FitbitAir.requiredPermissions())
                    if (enabled && Build.VERSION.SDK_INT >= 33 && (!test || !wrist))
                        permissions.add(Manifest.permission.POST_NOTIFICATIONS)
                    ask(host, permissions) {
                        if (enabled && wrist && !FitbitAir.hasPermissions(context)) {
                            result.error("BLUETOOTH_PERMISSION", "Allow Nearby devices or choose phone only.", null)
                        } else if (enabled && !wrist && !context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()) {
                            result.error("NOTIFICATIONS", "Enable notifications for Siptime in Settings.", null)
                        } else if (test) {
                            scope.launch {
                                result.success(if (wrist) pulse(context) else WaterPrompt.post(context, call.argument<Int>("glass") ?: 250))
                            }
                        } else {
                            runCatching { Timers.replace(context, requireNotNull(call.argument<String>("plan"))) }
                                .onSuccess { result.success(null) }
                                .onFailure { result.error("SCHEDULE", "Could not schedule reminders.", null) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            waiting = null
            result.error("PLATFORM", e.message, null)
        }
    }

    private fun ask(host: Activity, names: List<String>, after: () -> Unit) {
        val missing = names.filter { host.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }
        if (missing.isEmpty()) after() else {
            waiting = after
            host.requestPermissions(missing.toTypedArray(), 5814)
        }
    }
}
