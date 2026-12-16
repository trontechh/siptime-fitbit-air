# Install Siptime

[Android](#android) · [iPhone](#iphone) · [First reminder](#set-your-first-reminder) · [Troubleshooting](#troubleshooting) · [Back to Siptime](../README.md)

You can use Siptime entirely on your phone. Start there to check notifications before adding an optional wrist vibration.

## Android

The prebuilt test APK runs on **ARM64 phones with Android 7.0 or newer**. No Flutter installation is needed on the phone.

1. On the phone, open the [v0.4.0 release](https://github.com/trontechh/siptime-fitbit-air/releases/tag/v0.4.0). Under **Assets**, download [Siptime-0.4.0-android-arm64.apk](https://github.com/trontechh/siptime-fitbit-air/releases/download/v0.4.0/Siptime-0.4.0-android-arm64.apk). The ZIP and tar.gz files contain source code.
2. Check the file came from `trontechh/siptime-fitbit-air`. You can [verify its checksum](#verify-the-apk) before installing.
3. Open the APK from **Downloads** and tap **Install**. If Android prompts you, allow installation for the browser or file manager you are using only if you trust this build. Return to the installer. You can turn that permission off again under **Settings → Apps → Special app access → Install unknown apps**. [Google’s installation guide](https://support.google.com/android/answer/9457058?hl=en) covers the setting and its risks.
4. Launch **Siptime** and [set your first reminder](#set-your-first-reminder).

### Verify the APK

The expected SHA-256 digest for the public v0.4.0 APK is

```text
81e9dec687ac4986dbd57f75e440716170e6275a23e179e5dd33cb3a692f8fdc
```

Download [SHA256SUMS](https://github.com/trontechh/siptime-fitbit-air/releases/download/v0.4.0/SHA256SUMS) beside the APK. On macOS, run `shasum -a 256 -c SHA256SUMS` in that folder. On Linux, run `sha256sum -c SHA256SUMS`. In Windows PowerShell, run `Get-FileHash .\Siptime-0.4.0-android-arm64.apk -Algorithm SHA256` and compare the output with the digest above. If it differs, discard the file.

### Updates and signing

This is an optimized test build signed with a **development key**. The package ID is `app.siptime.siptime`. The signing certificate's SHA-256 fingerprint is `91ac7a6be756d890db1b5fac7a1cf111906da12c1d00f24baa6f7662593c4060`.

To keep your log, install a newer build carrying the same signature over the existing one. A self-built APK normally has a different signature. If Android reports a package conflict, check the installed version and signer before doing anything else. **Uninstalling or clearing storage can erase your local plan and log.** Developers can use a separate application ID to test alongside this build.

### Fitbit Air on Android

1. Pair your Air with **Google Health** on this phone. Set band vibration to **Low** or **High** and keep Bluetooth on.
2. Open **Water plan → Delivery → Fitbit Air**. Tap **Test wrist tap** and grant **Nearby devices** if prompted.
3. Check for a vibration and verify that your previous strength setting is still selected in Google Health. An accepted Bluetooth command cannot prove you felt the tap.
4. Tap **Test notification** and allow alerts. Save the plan and enable **Reminders**. A scheduled wrist cue also posts a phone reminder.

The optional **Timing settings** button opens Android's **Alarms & reminders** access. Without it, Android may delay a reminder while idle. After changing this permission, reopen Siptime and check the next time.

## iPhone

The app requires **iOS 15 or later**, a Mac, Flutter and Xcode. The Android APK only works on Android.

1. Follow [Flutter’s iOS setup](https://docs.flutter.dev/platform-integration/ios/setup). Connect your iPhone, trust the Mac and enable Developer Mode if prompted.
2. In Terminal run

   ```sh
   git clone https://github.com/trontechh/siptime-fitbit-air.git
   cd siptime-fitbit-air
   flutter pub get
   open ios/Runner.xcworkspace
   ```

3. In Xcode select the **Runner** target and open **Signing & Capabilities**. Choose your development team, enable automatic signing and use a unique bundle identifier if the default is unavailable.
4. Select your iPhone as the destination and click **Run**. Allow notifications in Siptime. In **Delivery**, choose **Phone only**, tap **Test in 8 seconds** and lock the phone.

### Fitbit Air on iPhone

This optional route requires **iOS 27+**, the separate [AirBuzz app](https://github.com/octavi42/airbuzz-app) and a Shortcuts automation. You can continue with phone reminders on earlier versions.

1. Pair the Air in Google Health. In AirBuzz, test **Quick**.
2. In **Shortcuts → Automation**, create a **Notification** automation for Siptime. Filter the notification title to **Water break**. This keeps phone-only **Drink water** alerts separate.
3. Select **Run Immediately**. Add **Buzz My Air**, choose **Quick** and allow it to run while locked.
4. In Siptime choose **Delivery → Fitbit Air**, tap **Test in 8 seconds** and lock your phone. Save the plan and enable reminders.

Siptime cannot confirm delivery through Shortcuts. AirBuzz is developed separately and is not bundled with Siptime.

## Set your first reminder

1. Tap the sliders in the upper left. Use **Auto** to calculate reminders from your daily goal and glass size. Select the days you want. Set wake-up and bedtime within the same calendar day and allow at least 15 minutes per reminder.
2. Choose **Delivery → Phone only** and send a test. Expand the notification. **Skip** dismisses it. **Drank** records a real entry for the volume shown, even on a test. Remove accidental entries using the history button in the upper right.
3. Tap **Save plan**, then switch on **Reminders**. Check the next time on the dashboard.
4. To test a scheduled reminder soon, choose **Times**, select today and add a time a few minutes ahead. Save, enable reminders and lock your phone. Switch back to your preferred plan afterward.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| No phone alert | Allow notifications. Check the Reminders switch, selected weekday and next time. On Android, reaching your goal pauses the rest of today's alerts. Reopen Siptime after a force stop. |
| Actions hidden | Expand the Android notification or press and hold the iPhone alert. Tap the card to log another amount in the app. |
| Phone alerts work but the Air stays still | Check pairing, vibration strength, Bluetooth and proximity. Wait for Google Health to finish syncing before testing again. On iPhone, verify the exact automation title and test AirBuzz separately. |
| “Wrist unconfirmed” | The band may already have vibrated. Siptime avoids automatically repeating an uncertain command. Check the last result under Delivery. |
| Schedule rejected on iPhone | Siptime allows 60 recurring requests. An every-day plan uses one per time. Other plans use one per selected weekday per time. Reduce times or select every day. |
| A band tap didn't log water | Siptime can send a vibration request but cannot read tap gestures. Log in Siptime or choose **Drank** on your phone. |

Still stuck? [Open an issue](https://github.com/trontechh/siptime-fitbit-air/issues/new/choose) with the app version, OS version and steps to reproduce. Remove personal information and device identifiers first.
