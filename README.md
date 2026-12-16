<p align="center">
  <img src="ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png" width="86" alt="Siptime water drop">
</p>
<h1 align="center">Siptime</h1>
<p align="center">
  Water reminders for your phone and Fitbit Air.<br>
  Pick a daily goal, set your waking hours and log a drink right from the notification.
</p>
<p align="center">
  <strong><a href="https://github.com/trontechh/siptime-fitbit-air/releases/download/v0.4.0/Siptime-0.4.0-android-arm64.apk">Download the Android APK</a></strong>
  · <a href="docs/INSTALL.md">Installation guide</a>
  · <a href="#build-from-source">Build from source</a>
  · <a href="CONTRIBUTING.md">Contribute</a>
</p>

<p align="center">
  <img src="docs/siptime-home.png" width="30%" alt="Siptime dashboard with 1,100 mL logged, a weekly view and the Reminders switch">
  &nbsp;
  <img src="docs/siptime-plan.png" width="30%" alt="Auto plan showing eight reminders between 8 AM and 10 PM">
  &nbsp;
  <img src="docs/siptime-portions.png" width="30%" alt="Log two sips, half a glass, a bottle or a custom amount">
</p>

## Try Siptime

**Android 7+ · ARM64** — Open the [v0.4.0 test release](https://github.com/trontechh/siptime-fitbit-air/releases/tag/v0.4.0) on your phone. Under **Assets**, tap **Siptime-0.4.0-android-arm64.apk**, open the download and choose **Install**. This build uses a development signing key. [Verify the file and review installation permissions](docs/INSTALL.md#android).

**iPhone · iOS 15+** — [Build and sign Siptime with Xcode](docs/INSTALL.md#iphone). There is no prebuilt iPhone download.

1. Open the sliders at the top left. Choose **Auto** and set your goal, glass size, sip size, hours and days.
2. Under **Delivery**, choose **Phone only** to start without a band or [set up Fitbit Air](docs/INSTALL.md#fitbit-air-on-android). Allow notifications and send a test.
3. Tap **Save plan**. Turn on **Reminders** on the dashboard. The same switch pauses reminders without erasing your plan.

## A day with Siptime

For example, a **2,000 mL** goal with a **250 mL** glass gives you **eight reminders**. If you wake at 7 AM and go to bed at 11 PM, the first comes at 8 AM and the last at 10 PM.

**Auto** places one reminder in the middle of each equal part of your day, rounded to five minutes. It adjusts the final portion if the goal isn't a whole number of glasses. Choose **Intervals** for a fixed frequency or **Times** to pick individual times.

On the dashboard, use **Sip** or **Glass** for a single drink. Tap **…** to count several, add a bottle or enter an exact volume. Open history or pick a day in the week to remove an entry.

### Reply without opening the app

Expand the reminder. **Drank** records the amount shown. **Skip** dismisses just this reminder. Tap the card itself to choose a different portion. Test reminders count too.

<p align="center">
  <img src="docs/siptime-notification.png" width="32%" alt="Light Android reminder with a 75 percent progress ring, Drank 250 mL and Skip">
  &nbsp;
  <img src="docs/siptime-notification-dark.png" width="32%" alt="Dark Android reminder with 500 mL left today and the same two actions">
</p>

## Fitbit Air support

| Feature | Android | iPhone |
| --- | --- | --- |
| Phone reminders and drink logging | Yes | Yes |
| Optional wrist vibration | [Direct Bluetooth preview](docs/INSTALL.md#fitbit-air-on-android) | [AirBuzz and Shortcuts](docs/INSTALL.md#fitbit-air-on-iphone) on iOS 27+ |
| When you reach your goal | Remaining alerts pause for the day | Scheduled alerts continue |
| Log by tapping the band | Unavailable | Unavailable |

Siptime is an independent project, unaffiliated with Google or Fitbit. Wrist vibration is experimental. The Android plugin uses an unofficial vibration preview on a paired band. Firmware and concurrent sync can affect delivery. **A wrist vibration never logs a drink.** Siptime cannot detect your taps on the Air.

The Android notification flow has been tested on an emulator. The iOS app compiles unsigned. Physical Fitbit Air and iPhone delivery still need device testing. See [troubleshooting](docs/INSTALL.md#troubleshooting) or [report a problem](https://github.com/trontechh/siptime-fitbit-air/issues/new/choose).

## Build from source

Install [Flutter](https://docs.flutter.dev/install) with Dart 3.12.2 or later in the 3.x series. The tested setup uses Flutter 3.44.6. Follow the [Android](https://docs.flutter.dev/platform-integration/android/setup) or [iOS](https://docs.flutter.dev/platform-integration/ios/setup) setup guide for your target.

```sh
git clone https://github.com/trontechh/siptime-fitbit-air.git
cd siptime-fitbit-air
flutter doctor -v
flutter pub get
flutter run
```

To make an Android test APK with JDK 17 and Android SDK 36, run

```sh
flutter build apk --release --target-platform android-arm64
```

Find it at `build/app/outputs/flutter-apk/app-release.apk`. A local build uses your own development key. [Read about signing and upgrades](docs/INSTALL.md#updates-and-signing) before replacing an existing installation.

The [Flutter app](lib) and [local plugin](packages/siptime_air) live together. Dart builds the schedule, Kotlin handles Android alarms and Bluetooth, and Swift schedules iOS notifications. No Rust toolchain or backend is required. See [development and tests](CONTRIBUTING.md).

## Privacy and license

Siptime stores your plan and water log on your phone. There is no Siptime account, analytics service or cloud sync. System backups can include app data. Google Health and AirBuzz are separate apps with their own data practices.

The original app and plugin are [MIT licensed](LICENSE). The Android integration builds on [Thore Koritzius’s fitbit-air](https://github.com/ThoreKoritzius/fitbit-air). See [third-party credits and licenses](THIRD_PARTY.md) for the native libraries and font.
