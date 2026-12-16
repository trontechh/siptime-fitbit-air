# Contributing to Siptime

[Install the app](docs/INSTALL.md) to try a change, or follow the [source setup](README.md#build-from-source) to work on the code. Open a focused pull request against `main`. Include the behavior you changed, how you tested it and, for visual changes, before and after screenshots with sample data.

## Where to start

| Area | Location |
| --- | --- |
| Dashboard, progress and history | [lib](lib) |
| Schedule calculation and Flutter channel | [siptime_air.dart](packages/siptime_air/lib/siptime_air.dart) |
| Android alarms, notification actions and Bluetooth | [Android plugin](packages/siptime_air/android/src/main/kotlin/app/siptime/siptime_air) |
| iPhone notifications and actions | [iOS plugin](packages/siptime_air/ios/siptime_air/Sources/siptime_air) |
| Native library provenance | [Third-party credits](THIRD_PARTY.md) |

## Check your changes

The first three checks use Flutter. The last command verifies the included native libraries using Python 3’s standard library.

```sh
flutter pub get
flutter analyze
flutter test
(cd packages/siptime_air && flutter pub get && flutter test)
python3 tool/verify_native.py
```

For Android, install SDK 36 and use JDK 17. Build the app once to generate local Android configuration and the Gradle wrapper, then run the plugin unit tests. Windows users can run `gradlew.bat :siptime_air:testDebugUnitTest` in `android`.

```sh
flutter build apk --release --target-platform android-arm64
(cd android && ./gradlew :siptime_air:testDebugUnitTest)
```

On macOS with Xcode, check the unsigned iOS build with `flutter build ios --release --no-codesign`. [Sign it in Xcode](docs/INSTALL.md#iphone) before device testing.

## Test on a phone

- Save a manual time a few minutes ahead. Switch reminders off and back on. Lock the phone and check that a single alert arrives.
- Expand the notification. Verify **Skip** leaves the total unchanged. Send another test and verify **Drank** increments the correct day exactly once. Remove the entry from history.
- On Android, reach the goal and confirm that the next reminder moves to the next selected day. Remove a drink and check that a remaining time today can return.
- If you have an Air, compare phone delivery, actual wrist vibration and the band’s strength setting before and after the test. Report the OS version and which route you tested. Distinguish a Bluetooth acknowledgement from a vibration you actually felt.

## Files and releases

The local plugin is part of this repository. Keep the app's `pubspec.lock` in version control. Avoid editing vendored code in place. When updating it, review the pinned upstream changes, refresh the checksums and license notices, and rerun the native tests.

The launcher resources and sky background can be regenerated with `flutter test tool/render_icons.dart` and `dart tool/sky.dart`. These commands overwrite the generated images.

Keep credentials, signing keys, local paths, notification logs and real drink histories out of commits and reports. APKs belong in GitHub Releases with a SHA-256 checksum. The default Gradle configuration uses a development key. Follow [Flutter’s signing guide](https://docs.flutter.dev/deployment/android) before store distribution.
