# Smart Watch For Elderly People

Prototype: ESP32 smart watch plus Android companion app. Not a saleable product.

## Layout
- `firmware/elderwatch/` ESP32 Arduino sketch (sensors, fall detection, BLE, power saving)
- `app/` Flutter Android app. One app, two modes: Elder and Family
- `firestore.rules` security rules for the live-data database
- `docs/DECISIONS.md` every design choice, rejected alternatives and reasons
- `docs/BLE_PROTOCOL.md` watch to phone packet format

## Sensors
GPS (NEO-6M), MAX30xx heart rate, accelerometer (fall detection), temperature sensor, contact (worn) sensor.

## How it works
Watch, BLE, elder phone, internet, family phones.
- Elder phone sends alerts by OneSignal push and live vitals to Firestore.
- Family phones pair by scanning a QR code on the elder phone.
- Live data is an overwrite loop (30 minutes), so the free database never fills.

## Status
Written but NOT compiled or tested on hardware. Expect first-build errors.

Not built:
- Android foreground service (background monitoring). Do after the first on-device test.
- Temperature sensor code: stub until the exact part is known.
- GPS power gating (needs a hardware change).

## One-time setup
1. App: follow `app/ANDROID_SETUP.md`.
2. Firebase (free Spark plan, no card): create a project. Add an Android app with package `com.team.elderwatch.elder_watch` (check `applicationId` in `android/app/build.gradle`). Download `google-services.json` into `app/android/app/`. Create a Firestore database. Paste `firestore.rules` into its Rules tab and publish.
3. Firebase, Project settings, Service accounts: generate a private key (JSON) for OneSignal.
4. OneSignal (free): new app, platform Google Android (FCM), upload that JSON. Copy the App ID and REST API key.
5. Run: `flutter run --dart-define=ONESIGNAL_APP_ID=<id> --dart-define=ONESIGNAL_REST_KEY=<key>`
6. Elder phone: choose "The person wearing the watch", then "Pair family" to show the QR code.
7. Family phone: choose "Family member: scan QR code".

Without the keys or `google-services.json`, the app still runs and shows the watch locally.
Unconfirmed: that the free OneSignal plan allows REST API sending. Test step 5 and 7 end to end first.
