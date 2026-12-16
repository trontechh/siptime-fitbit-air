package app.siptime.siptime_air

import android.app.*
import android.app.job.*
import android.content.*
import android.os.*
import java.util.Calendar
import kotlinx.coroutines.*
import org.json.JSONObject

internal object Timers {
    private const val TICK = "app.siptime.air.REMIND"
    const val JOB = 30541

    private fun intent(c: Context, due: Long) = PendingIntent.getBroadcast(
        c, 30542, Intent(c, ReminderReceiver::class.java).setAction(TICK).putExtra("due", due),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun replace(c: Context, json: String) {
        val store = c.prefs()
        val old = store.getString("plan", null)
        val revision = store.getLong("revision", 0L) + 1L
        JSONObject(json)
        check(store.edit().putString("plan", json).putLong("revision", revision).commit())
        try {
            arm(c)
            WaterPrompt.dismiss(c)
        } catch (e: Exception) {
            store.edit().putString("plan", old).commit()
            arm(c)
            throw e
        }
    }

    fun complete(c: Context, plan: JSONObject) = WaterPrompt.remaining(c, plan) <= 0

    // Match local calendar minutes so the schedule follows daylight saving.
    private fun next(plan: JSONObject, now: Long, skipToday: Boolean): Long {
        if (!plan.getBoolean("enabled")) return 0
        val days = plan.getJSONArray("days")
        val times = plan.getJSONArray("minutes")
        val anchor = Calendar.getInstance().apply { timeInMillis = now }
        for (offset in (if (skipToday) 1 else 0)..7) {
            val day = (anchor.clone() as Calendar).apply { add(Calendar.DATE, offset) }
            val weekday = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            if ((0 until days.length()).none { days.getInt(it) == weekday }) continue
            for (i in 0 until times.length()) {
                val minute = times.getInt(i)
                val candidate = (day.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, minute / 60)
                    set(Calendar.MINUTE, minute % 60)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                if (candidate.timeInMillis > now && candidate.get(Calendar.HOUR_OF_DAY) == minute / 60)
                    return candidate.timeInMillis
            }
        }
        error("Empty reminder plan")
    }

    fun arm(c: Context) {
        val store = c.prefs()
        val plan = store.getString("plan", null) ?: return
        val schedule = JSONObject(plan)
        val due = next(schedule, System.currentTimeMillis(), complete(c, schedule))
        val manager = c.getSystemService(AlarmManager::class.java)
        val alarm = intent(c, due)
        if (due == 0L) manager.cancel(alarm)
        else if (c.exact()) {
            try {
                manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, alarm)
            } catch (_: SecurityException) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, alarm)
            }
        } else manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, alarm)
        store.edit().putLong("due", due).apply()
    }

    fun receive(c: Context, intent: Intent) {
        val store = c.prefs()
        if (intent.action == WaterPrompt.REPLY) return WaterPrompt.respond(c, intent)
        if (intent.action != TICK) return arm(c)
        val due = intent.getLongExtra("due", 0L)
        if (due == 0L || due != store.getLong("due", 0L)) return
        val plan = JSONObject(store.getString("plan", null) ?: return)
        arm(c)
        if (!plan.getBoolean("enabled") || !fresh(due, plan) || complete(c, plan)) return
        val time = Calendar.getInstance().apply { timeInMillis = due }
        val minute = time.get(Calendar.HOUR_OF_DAY)*60 + time.get(Calendar.MINUTE)
        val slots = plan.getJSONArray("minutes")
        val index = (0 until slots.length()).indexOfFirst { slots.getInt(it) == minute }
        val glass = plan.optInt("glass", 250)
        val ml = plan.optJSONArray("amounts")?.optInt(index, glass) ?: glass
        val phone = WaterPrompt.post(c, ml)
        record(c, phone)
        if (!plan.getBoolean("wrist")) return
        // A GATT session can outlast a BroadcastReceiver. Let Android own it.
        val job = JobInfo.Builder(JOB, ComponentName(c, PulseJob::class.java))
            .setOverrideDeadline(0)
            .setExtras(PersistableBundle().apply {
                putLong("due", due)
                putString("phone", phone)
                putLong("revision", store.getLong("revision", 0L))
            }).build()
        if (c.getSystemService(JobScheduler::class.java).schedule(job) != JobScheduler.RESULT_SUCCESS)
            record(c, "JOB_FAILED/$phone")
    }

    fun fresh(due: Long, plan: JSONObject): Boolean {
        val now = System.currentTimeMillis()
        val then = Calendar.getInstance().apply { timeInMillis = due }
        val current = Calendar.getInstance()
        val minutes = plan.getJSONArray("minutes")
        val cutoff = minutes.getInt(minutes.length() - 1)
        return now - due in 0L..(15 * 60_000L) &&
            then.get(Calendar.DAY_OF_YEAR) == current.get(Calendar.DAY_OF_YEAR) &&
            current.get(Calendar.HOUR_OF_DAY) * 60 + current.get(Calendar.MINUTE) <= cutoff + 5
    }

    fun record(c: Context, outcome: String) {
        c.prefs().edit().putString("last", outcome).putLong("at", System.currentTimeMillis()).apply()
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Timers.receive(context, intent)
}

class PulseJob : JobService() {
    private var job: Job? = null
    override fun onStartJob(params: JobParameters): Boolean {
        val store = prefs()
        val revision = params.extras.getLong("revision")
        val due = params.extras.getLong("due")
        val plan = JSONObject(store.getString("plan", null) ?: return false)
        if (revision != store.getLong("revision", 0L) || !plan.getBoolean("enabled") ||
            !Timers.fresh(due, plan) || Timers.complete(this, plan) ||
            store.getLong("claimed", 0L) == due) return false
        // Never retry a write whose acknowledgement may have been lost.
        if (!store.edit().putLong("claimed", due).commit()) return false
        job = MainScope().launch {
            val response = pulse(applicationContext)
            if (revision == store.getLong("revision", 0L)) {
                val phone = params.extras.getString("phone")
                Timers.record(applicationContext, "$response/$phone")
            }
            jobFinished(params, false)
        }
        return true
    }
    override fun onStopJob(params: JobParameters): Boolean {
        job?.cancel()
        return false
    }
}
