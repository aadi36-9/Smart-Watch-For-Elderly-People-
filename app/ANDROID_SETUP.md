# Android setup (one-time)

The Dart code is here. The Android project files are not, because Flutter was not available where this was written.
Generate them on your machine:

```bash
cd app
flutter create --project-name elder_watch --platforms=android --org com.team.elderwatch .
flutter pub get
```
This makes the Android package name **`com.team.elderwatch.elder_watch`**. Use exactly that name when you add the app in Firebase.
`flutter create` keeps the existing `lib/` and `pubspec.yaml`. If `pub get` fails on a version, loosen the version in `pubspec.yaml`.

## Edit `android/app/src/main/AndroidManifest.xml`
Add inside `<manifest>`, above `<application>`:
```xml
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.INTERNET"/>
```

## Edit `android/app/build.gradle`
`flutter_local_notifications` needs core library desugaring:
```gradle
android {
    compileOptions { coreLibraryDesugaringEnabled true }
    defaultConfig { minSdkVersion 23 }
}
dependencies { coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4' }
```

## Firebase wiring
After you put `google-services.json` in `android/app/`, apply the Google services plugin.
Easiest: run `dart pub global activate flutterfire_cli` then `flutterfire configure` inside `app/`. It wires Gradle for you.
Set `minSdkVersion 23` (the QR scanner needs it).

## Run
Use a real phone. The emulator has no Bluetooth.
```bash
flutter run
```
