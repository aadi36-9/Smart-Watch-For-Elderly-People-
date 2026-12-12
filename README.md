# Smart Watch For Elderly People

Prototype: ESP32 smart watch plus Android companion app. Not a saleable product.

## Layout
- `firmware/elderwatch/` ESP32 Arduino sketch (sensors, fall detection, BLE)
- `app/` Flutter Android app (BLE link, live vitals, alerts, out-of-range detection)
- `docs/DECISIONS.md` every design choice, rejected alternatives and reasons
- `docs/BLE_PROTOCOL.md` watch ⇄ phone packet format

## Sensors
GPS (NEO-6M), MAX30xx heart rate, accelerometer (fall detection), temperature sensor, contact (worn) sensor.

## Status
- Written but NOT yet compiled or tested on hardware.
- Family alerts: OneSignal push (free tier). One app, two modes: Elder and Family. Written, untested. To enable:
  1. Make a free Firebase project (Spark plan, no card). Project settings, Service accounts, generate a private key (JSON).
  2. Make a free OneSignal account. New app, platform Google Android (FCM), upload that JSON.
  3. Copy the OneSignal App ID and the REST API key (Settings, Keys & IDs).
  4. Run: `flutter run --dart-define=ONESIGNAL_APP_ID=<id> --dart-define=ONESIGNAL_REST_KEY=<key>`
  5. Elder phone: choose "The person wearing the watch". It shows a 6-character family code.
  6. Family phone: choose family, enter the code.
  Without the keys, alerts stay on the elder's phone only.
  Unconfirmed: that the free plan allows REST API sending. Test step 4 end to end first.
- Android foreground service (background monitoring): not built. Do after the first successful on-device test.
- Temperature sensor: stub until the exact part is confirmed.

Start with `app/ANDROID_SETUP.md`, then flash the sketch.
