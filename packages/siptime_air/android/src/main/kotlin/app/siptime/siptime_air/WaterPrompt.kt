package app.siptime.siptime_air

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import java.text.NumberFormat
import java.util.Calendar
import java.util.UUID
import org.json.JSONArray
import org.json.JSONObject

/** Only the current phone prompt can be answered. No Flutter engine is needed. */
internal object WaterPrompt {
    const val REPLY = "app.siptime.air.REPLY"
    private const val ID = 41
    private const val TOKEN = "waterPrompt"
    private const val CHANNEL = "water"

    private fun today(): String {
        val d = Calendar.getInstance()
        return (d.get(Calendar.YEAR) * 10000 + (d.get(Calendar.MONTH) + 1) * 100 + d.get(Calendar.DATE)).toString()
    }

    fun remaining(c: Context, plan: JSONObject): Int {
        val goal = plan.optInt("goal", 2000)
        val log = c.prefs().getString("log", null) ?: return goal
        val entries = JSONObject(log).optJSONArray(today()) ?: return goal
        return goal - (0 until entries.length()).sumOf { entries.getJSONObject(it).getInt("ml") }
    }

    fun dismiss(c: Context) {
        c.prefs().edit().remove(TOKEN).apply()
        c.getSystemService(NotificationManager::class.java).cancel(ID)
    }

    fun post(c: Context, serving: Int): String {
        val manager = c.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return "NOTIFICATIONS"
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Water reminders", NotificationManager.IMPORTANCE_DEFAULT))
            if (manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE) return "NOTIFICATIONS"
            Notification.Builder(c, CHANNEL)
        } else @Suppress("DEPRECATION") Notification.Builder(c)
        val plan = JSONObject(c.prefs().getString("plan", null) ?: "{}")
        val left = remaining(c, plan)
        val amount = if (left > 0) minOf(left, serving) else serving
        val day = today()
        val token = UUID.randomUUID().toString()
        fun response(yes: Boolean): PendingIntent {
            val pick = Intent(c, ReminderReceiver::class.java)
                .setAction(REPLY)
                .setData(Uri.parse("siptime://answer/$token/$yes"))
                .putExtra("token", token).putExtra("date", day)
                .putExtra("yes", yes).putExtra("ml", amount)
            return PendingIntent.getBroadcast(c, 0, pick,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT)
        }
        val open = c.packageManager.getLaunchIntentForPackage(c.packageName)
        if (open != null) builder.setContentIntent(PendingIntent.getActivity(c, 1, open, PendingIntent.FLAG_IMMUTABLE))
        val goal = plan.optInt("goal", 2000)
        val logged = goal - left
        val pct = if (left <= 0) 100 else ((100L * logged + goal / 2) / goal).toInt().coerceIn(0, 99)
        val format = NumberFormat.getIntegerInstance()
        val title = "Time for a sip"
        val total = "${format.format(logged)} of ${format.format(goal)} mL"
        val toGo = if (left > 0) "${format.format(left)} mL left today" else "Daily goal reached"
        val expanded = RemoteViews(c.packageName, R.layout.sip_question).apply {
            setTextViewText(R.id.sip_prompt, title)
            setTextViewText(R.id.sip_total, total)
            setTextViewText(R.id.sip_to_go, toGo)
            setImageViewBitmap(R.id.sip_dial, waterDial(pct))
            setTextViewText(R.id.sip_percent, "$pct%")
            setContentDescription(R.id.sip_percent, "$pct% of your daily goal")
            setProgressBar(R.id.sip_bar, goal, logged.coerceIn(0, goal), false)
            setTextViewText(R.id.sip_log, "＋ Drank $amount mL")
            setTextViewText(R.id.sip_skip, "Skip")
            setOnClickPendingIntent(R.id.sip_log, response(true))
            setOnClickPendingIntent(R.id.sip_skip, response(false))
        }
        val prompt = builder.setSmallIcon(R.drawable.sip_drop).setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setColor(0xFF087997.toInt())
            .setContentTitle(title).setContentText("$total  ·  $pct%")
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomBigContentView(expanded).build()
        return try {
            if (!c.prefs().edit().putString(TOKEN, token).commit()) return "NOTIFICATIONS"
            manager.notify(ID, prompt)
            "phone"
        } catch (_: SecurityException) { "NOTIFICATIONS" }
    }

    fun respond(c: Context, intent: Intent) {
        val prefs = c.prefs()
        val token = intent.getStringExtra("token") ?: return
        if (prefs.getString(TOKEN, null) != token) return
        val day = today()
        val ml = intent.getIntExtra("ml", 0)
        if (!intent.getBooleanExtra("yes", false) || day != intent.getStringExtra("date") || ml !in 1..2000) {
            dismiss(c)
            return
        }
        val plan = JSONObject(prefs.getString("plan", null) ?: "{}")
        val log = JSONObject(prefs.getString("log", null) ?: "{}")
        val entries = log.optJSONArray(day) ?: JSONArray()
        val entry = JSONObject().put("at", System.currentTimeMillis()).put("ml", ml)
            .put("goal", plan.optInt("goal", 2000))
        if (ml == plan.optInt("glass", 250)) entry.put("glasses", 1)
        entries.put(entry)
        log.put(day, entries)
        // Claim the unique prompt in the same transaction as the drink.
        if (prefs.edit().remove(TOKEN).putString("log", log.toString()).commit()) {
            c.getSystemService(NotificationManager::class.java).cancel(ID)
            Timers.arm(c)
        }
    }
}
