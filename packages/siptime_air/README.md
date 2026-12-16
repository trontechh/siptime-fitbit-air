# siptime_air

Local Flutter plugin for Siptime. The API lives in lib/siptime_air.dart. WaterPlan validates and normalizes local minutes and ISO weekdays. SiptimeAir exposes status, save, test, saveLog, onLogChanged and settings shortcuts. Auto generates the wall-clock minutes and serving sizes in Dart. Register bundled licenses at startup.

## Notification replies

The native receivers can log a Drank response in the same local calendar-day format as the Flutter dashboard. Skip dismisses the prompt. Changing plans or editing the log clears delivered prompts. Flutter reloads the log on resume and when a response arrives. A compare-and-save check prevents a stale Flutter view from overwriting a background reply.

## Android

The native adapter calls the MIT [fitbit-air Android core](https://github.com/ThoreKoritzius/fitbit-air/tree/94a8e4419da359491962822e17ce1001d62a951e/android/core) directly. The plugin does not depend on its Flutter wrapper. The unmodified core, four upstream test suites, checksums and license notices are in android/vendor. Golden Gate is Apache 2.0, with additional notices for Mbed TLS and lwIP in notices.txt.

A single preview command sends the alternate vibration strength followed by the original strength together. Acceptance and a matching readback are both required. The client closes after each attempt. Ambiguous writes are never retried. See also [FitNotes](https://github.com/mskian/fitnotes) for the schedule and fallback context. No source from FitNotes was copied.

AlarmManager holds the next occurrence. The receiver arms the next alarm, posts the phone question and defers Bluetooth to a JobService. The notification uses immutable one-shot actions and a single-use token. Reaching the daily goal skips the rest of the day. Revision and timestamp checks suppress stale or duplicate jobs. System clock, time zone, boot and app changes rearm the alarm. Android may delay delivery without exact timing access. Reopen the app if this permission gets revoked. Force stopping the app can also prevent delivery until reopened.

## iOS

The native adapter schedules recurring UNCalendarNotificationTrigger requests. Call SiptimeAirPlugin.prepareNotifications() during application launch to handle background Drank and Skip actions before Flutter initializes. The app uses the public Shortcuts action provided by the independent AirBuzz app. Its implementation is not bundled. There is no direct iOS Bluetooth client. See the parent README for setup and tests.
