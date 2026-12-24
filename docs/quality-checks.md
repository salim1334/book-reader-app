# Local quality checks

Run from the mobile_app directory with Flutter on PATH:

    dart format --output=none --set-exit-if-changed <changed Dart files>
    flutter analyze --no-pub --no-fatal-infos
    flutter test --no-pub
    flutter build apk --debug --no-pub

Use the installed SDK matching pubspec.yaml. Run flutter pub get first when dependencies change. Check changed source formatting while the existing project is being brought into compliance. Android builds require the Android SDK and Gradle dependencies.

Release builds require an explicit HTTPS API URL, for example `--dart-define=API_BASE_URL=https://islamickitab.com/api/`. The app rejects missing, loopback or credential-bearing release URLs at startup. Keep server secrets out of mobile builds.

## Compatibility adapters

- `UiCopy.legacy` supports screens that still use `AppTexts`. Remove each legacy key after its callers use generated ARB resources; remove the bridge when no callers remain.
- `AudioPlayerService` supports the old audio controller tests. Migrate those tests to `AudioController` before removing the adapter and its unused route components.
- `BookRepository` remains the facade while feature callers move to focused stores. Keep personal state and download deletion semantics covered when replacing it.

For a focused regression, pass the relevant test path to flutter test. Run the full suite before merging changes to shared code. Device checks for playback, system insets, RTL and recovery are recorded separately in Book_Library/docs/quality/baseline.md.

## Isolated Android profile benchmark

The fixture uses an in-memory SQLite database, a generated PDF and a loopback download. It reports `QUALITY` entries in logcat. It does not measure production network speed or real audio interruptions.

On PowerShell, with a connected Android device:

    $env:BOOK_QUALITY_PROFILE = 'true'
    flutter build apk --profile --no-pub -t tool/quality_profile.dart --dart-define=QUALITY_PROFILE=true
    Remove-Item Env:BOOK_QUALITY_PROFILE
    adb shell pm list packages --user 0 com.alarmtech.sadatkemal.quality20261224

Verify the APK package with `aapt dump badging` and verify that the package is absent on the device before installing. Install the generated profile APK with `adb install` (without `-r`), then start `com.alarmtech.sadatkemal.quality20261224/com.alarmtech.sadatkemal.MainActivity`. Read results with `adb logcat -s flutter`. The separate package ID protects the installed production app and its data. If that package already exists, choose a new ID before installing. The environment variable is opt-in and applies only to profile builds.
