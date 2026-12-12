# Design decisions log

Every choice, the alternatives we rejected, and why. Use this to explain the project in viva/demo.
Confidence tags: **[Certain]** hard fact, **[Likely]** strong inference, **[Guessing]** assumption to verify.

---

## D1. Android only (no iOS)
- **Chosen:** Android only.
- **Rejected:** iOS + Android.
- **Why:** Prototype, not a product. iOS needs a Mac, an Apple developer account, and stricter background-BLE rules. Revisit only if launched as a product.
- **Cost of this choice:** Family members with iPhones cannot use it. Acceptable for a prototype.

## D2. Mobile app first, no website
- **Chosen:** One Android app. No web dashboard for now.
- **Rejected:** Web dashboard, web+app.
- **Why:** [Certain] Browsers cannot reliably do BLE (Web Bluetooth: Chrome/Edge only, never iOS). The phone must be the bridge to the watch, so the app is the core. A website adds work without helping the watch link.
- **Later option:** A family web dashboard that only reads from the cloud. Not needed for the prototype.

## D3. Flutter for the app
- **Chosen:** Flutter (Dart).
- **Rejected:** Native Kotlin, React Native.
- **Why:** [Likely] One codebase, mature BLE package (`flutter_blue_plus`), easy UI. If iOS or web is wanted later, the same code mostly carries over. Kotlin would be Android-locked; React Native BLE libraries are less reliable.
- **Risk:** Background BLE on Android needs a foreground service (see D9).

## D4. BLE between watch and phone
- **Chosen:** Bluetooth Low Energy (ESP32 built-in).
- **Rejected:** WiFi, Bluetooth Classic, GSM/SIM module.
- **Why:**
  - WiFi: needs a router; fails outdoors. Drains battery.
  - Classic Bluetooth: higher power draw; no benefit for small sensor packets.
  - GSM (SIM800/SIM7600): works with no phone at all, but costs more, needs a SIM and data plan, and adds bulk. Out of prototype scope.
- **Cost:** [Certain] BLE range is about 10 m. If the phone is left behind, the watch cannot reach the internet. See D8.

## D5. Alerts travel watch → phone → cloud → family phones
- **Chosen:** The watch sends BLE alerts to the elder's phone. The phone posts them to a cloud backend. The backend pushes to family phones.
- **Why:** The watch has no internet path of its own. The phone supplies it. Family devices are not near the watch, so the cloud is the only way to reach them.
- **Final choice: OneSignal push, with a Family mode in the same app.** The elder's phone calls the OneSignal REST API. OneSignal pushes to every family phone that joined with the same family code. See `app/lib/services/onesignal_cloud_sink.dart`.
  - **Why:** Family gets real push notifications in a proper app, even when it is closed. [Certain] Free for up to 1,000 monthly users on mobile push (OneSignal free plan, 2026). No server and no card for us.
  - **Why not Telegram (tried first, dropped):** Free and simple, but the team wanted a proper app feel for family, not a chat group.
  - **Why not Firebase push:** [Certain] FCM is free, but sending needs trusted server code. Cloud Functions need the paid Blaze plan (card). The shortcut of embedding a service-account key in the app exposes the whole Firebase project.
  - **Why not ntfy.sh:** Topics are public-by-name. Health and GPS data should not sit on an open channel.
  - **Why not WhatsApp / SMS:** [Likely] Paid. WhatsApp needs business verification. SMS in India needs DLT registration.
  - **Pairing:** The elder app makes a 6-character family code. Each family phone enters it and logs in to OneSignal as `family-<code>`. The elder app sends to that id. Anyone who knows the code receives alerts, so treat it like a password.
  - **Risk:** [Certain] The OneSignal REST API key is inside the elder app build. Anyone who extracts it can send pushes to your app. OK for a prototype, not for a product. It is passed with `--dart-define`, never committed.
  - **Unconfirmed:** [Guessing] That the free plan allows REST API sending. Test this first.
  - **Limit:** Family sees alerts only. There is no live vitals view for family, because that needs a database. Alert history on the family phone only fills while the app is open or when a notification is tapped.
  - **Setup cost:** OneSignal needs an FCM credential. That is a free Firebase project (Spark plan, no card) whose service-account key you upload to OneSignal.
  - **Status:** Built, untested.
- **Rejected:** Direct watch→family BLE (range), Telegram (no app feel), Firebase (see above).

## D6. Fall detection runs on the watch, not the phone
- **Chosen:** The ESP32 runs the fall algorithm on accelerometer data.
- **Rejected:** Streaming raw accelerometer data to the phone for detection.
- **Why:** Falls happen in about a second. Streaming raw data at 50 Hz over BLE wastes battery. Detection must work even if BLE drops mid-fall. The watch can buzz and queue the alert on its own.

## D7. Threshold-based fall detection, not ML
- **Chosen:** Impact above 2.5 g, then about 2 s of near-stillness.
- **Rejected:** Trained ML model.
- **Why:** [Likely] No labeled fall dataset, little time, and a threshold rule is explainable. The stillness check cuts false alarms from sitting down hard or dropping the watch.
- **Known weakness:** [Guessing] Thresholds need tuning on real movement. Expect false positives and some misses.
- **Tunable:** `FALL_IMPACT_G`, `FALL_STILL_DEV_G` in the firmware.

## D8. "Phone left at home" handling: two paths, not one
- **Problem:** A notification on the phone cannot reach an elder who forgot the phone.
- **Chosen:**
  1. **Watch buzzes** after the BLE link is lost for 20 s. This works with no phone. It is the only thing that reaches the elder.
  2. **Phone app** detects the disconnect and (a) shows a local notification, which helps if the elder has the phone but left the watch, and (b) pushes a "watch out of range" status to family via the cloud sink.
- **Why both:** Same event, two different people who need to know.
- **Remaining gap:** [Certain] If the phone stays home, falls are still not reported to family. Only a SIM module on the watch closes that gap (see D4).

## D9. Android foreground service for background BLE
- **Why:** [Certain] Android kills idle background apps. Without a foreground service, monitoring stops when the screen is off.
- **Status:** NOT wired yet. Next step after the basic link works.

## D10. Compact binary BLE packets, not JSON
- **Chosen:** Fixed 17-byte little-endian vitals packet. See `docs/BLE_PROTOCOL.md`.
- **Rejected:** JSON text.
- **Why:** Default BLE payload is 20 bytes. JSON would not fit and would need fragmentation. Binary fits in one notification.

## D11. Arduino framework + NimBLE on the ESP32
- **Chosen:** Arduino core, `NimBLE-Arduino` 1.4.x.
- **Rejected:** ESP-IDF, MicroPython, default Bluedroid BLE stack.
- **Why:** Arduino has libraries for every sensor we use and is easy for the team. NimBLE uses far less RAM and flash than Bluedroid, which matters when GPS, I2C sensors and BLE run together. ESP-IDF is more powerful but slower to learn.

## D12. Sensor assumptions (VERIFY THESE)
- **MAX30 heart sensor:** [Guessing] MAX30102. The SparkFun `MAX3010x` library supports it. If you have a MAX30100, the library and code differ.
- **GPS:** [Likely] u-blox NEO-6M. Needs sky view. [Certain] A cold start can take minutes, and it often has no fix indoors. Demo it outdoors.
- **Accelerometer:** [Guessing] MPU6050 over I2C at address 0x68. If it is an ADXL345, the register code changes.
- **Temperature:** [Guessing] unknown part. "Dr Trust" is a thermometer brand. The firmware returns "no reading" until we know the real sensor. Needs your answer.
- **Contact sensor:** [Guessing] a digital pin that reads HIGH when the watch is worn. Used to ignore readings when the watch is off the wrist and to alert on removal.
- **SpO2:** MAX30102 can measure it, but the algorithm is heavy. The packet reserves a field. v1 sends 0.

## D13. Alert thresholds (starting values, tunable)
- Heart rate: above 120 or below 45 bpm, sustained 30 s. [Guessing] These are generic adult values. Elderly resting ranges vary. A clinician should set real values.
- Fever: 38.0 °C or above.
- Each alert type has a cooldown so family is not spammed.
- This is a prototype. It is not a medical device.
