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
  - **Pairing:** The elder app makes a 128-bit random token and shows it as a QR code (D14). Each family phone scans it and logs in to OneSignal as `family-<token>`. The elder app pushes to that id.
  - **Risk:** [Certain] The OneSignal REST API key is inside the elder app build. Anyone who extracts it can send pushes to your app. OK for a prototype, not for a product. It is passed with `--dart-define`, never committed.
  - **Unconfirmed:** [Guessing] That the free plan allows REST API sending. Test this first.
  - **Live vitals for family:** see D15 (database).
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

## D14. QR code pairing, with a long random token
- **Chosen:** Elder phone shows a QR code holding `elderwatch://pair/<32 hex chars>` (128 random bits). Family scans it with the app camera.
- **Rejected:** Typed 6-character code.
- **Why:** [Certain] A 6-character code has about 1 billion combinations and gets typed, shouted and shoulder-surfed. 128 random bits cannot be guessed. Nobody types it, so it can be long.
- **Honest limit:** [Certain] A QR code is still a secret. Anyone who photographs it gets in. So the QR sits behind a "Pair family" button, not on the main screen.
- **Revoking:** "New code (unpair all)" makes a new token. Old family phones stop receiving data. Family must scan again.
- **Cost:** needs the camera permission on the family phone.

## D15. Database for live vitals: Firestore, as a fixed-size overwrite loop
- **Your requirement:** data must not fill the free limit; delete after 15-30 minutes.
- **Chosen:** Do not delete at all. Overwrite.
  - `rooms/{token}/live/latest`: one document, rewritten every 15 s.
  - `rooms/{token}/hist/{0..29}`: 30 documents, one per minute, reused on a 30-minute loop. This feeds the 30-minute heart-rate graph.
  - `rooms/{token}/alerts/{minute%60}_{type}`: alerts, reused on a 60-minute loop.
- **Why:** A delete job needs a server (Cloud Functions needs a card) or the phone to be on. An overwrite loop needs neither. Storage is fixed at about 100 small documents per elder. Data older than 30 minutes (or 60 for alerts) is overwritten as new data arrives and hidden by the app.
- **Why Firestore:** Free Spark plan, no card, live updates to family phones, and the Firebase project already exists for the OneSignal key (D5).
- **Quota math:** [Likely] The Spark limits are about 20,000 writes and 50,000 reads per day. We write at most about 5,760 (live) + 1,440 (history) per day, plus alerts. Each family phone reads about 5,760 per day. [Guessing] Check the current limits in the Firebase console.
- **Access control:** `firestore.rules`. The token is part of the path. Rooms cannot be listed, so tokens cannot be found. Clients cannot delete. Writes accept only known fields.
- **Risks:** [Certain] Anyone holding the token can also write fake data into that room. This is a prototype. [Certain] Data stops when the elder phone is off or out of range. The family screen shows "No recent data" after 60 s.
- **Offline:** Only one write may wait at a time, so the queue cannot pile up.
- **Medical data warning:** This is health and location data on a third-party service. Fine for a college prototype with test data. A product needs consent, encryption review and compliance work (India's DPDP Act).

## D16. Power saving (what we did and what we could not)
- **Reality:** [Certain] The ESP32 is not a smartwatch chip. Expect hours to about a day on a small battery, not days.
- **Done in firmware (all small, untested on hardware):**
  - CPU at 80 MHz instead of 240 MHz (`setCpuFrequencyMhz(80)`).
  - BLE connection interval 30-60 ms with slave latency 4, so the radio sleeps between events.
  - Heart sensor switched off when the contact sensor says the watch is off the wrist.
  - Vitals sent every 10 s (not 2 s) when not worn.
- **Not done, would help most:**
  - [Likely] GPS is the biggest drain (the NEO-6M draws tens of mA continuously). The real fix is a transistor or MOSFET that cuts GPS power, turning it on for a minute every few minutes or only after an alert. This needs a hardware change.
  - ESP32 light sleep between sensor reads. Needs more careful firmware work and testing.
  - A fuel gauge for real battery percentage. The packet reports "unknown" for now.
- **Why not more:** Without the real board, any deeper tuning is guessing.

## D17. Demo mode (fake watch) because hardware is not bought yet
- **Chosen:** A button in the elder app starts a fake watch: it feeds synthetic heart rate and temperature through the same code path as real BLE data, and a button fires a fake fall alert.
- **Why:** [Certain] Everything except BLE and the sensors can be tested now: OneSignal push, Firestore live data, QR pairing, the family screen, the stale-data warning. Hardware problems then cannot hide software problems later.
- **Limit:** [Certain] It proves nothing about BLE, sensors or fall-detection thresholds. Those need the real board.

## D18. REST API key is compiled into the elder app (known limitation)
- **Chosen:** The elder app calls the OneSignal REST API directly. The REST key is passed at build time with `--dart-define=ONESIGNAL_REST_KEY=...`.
- **Why:** [Certain] Zero cost and no server to host or maintain. Firebase server code needs the paid Blaze plan. A college prototype only needs alerts to work.
- **Rejected:**
  - Own backend server: needs hosting and upkeep. Breaks the zero-cost rule.
  - Firebase Cloud Functions: needs the paid Blaze plan (card).
  - Telegram bot: no proper app feel (see D5).
- **Security trade-off:** [Certain] `--dart-define` values are compiled into the APK. Anyone who unpacks the APK can read the key. They could then send push notifications to this app's users. They cannot read Firestore data. Firestore is protected by separate rules (D15).
- **Mitigations for the prototype:**
  - Share the APK only with team members.
  - Never commit the key. Never paste it in chat or WhatsApp.
  - The key can be deleted or rotated in the OneSignal dashboard at any time.
  - No IP allowlist on the key, because phone IP addresses change with every network.
- **If this goes beyond a prototype:** [Likely] Move sending to a small server that holds the key. The elder app would call that server with the pairing token. The server would check the token and send the push. The key would never leave the server.

## D19. Home and family tiles are sized by content, not by a fixed aspect ratio
- **Chosen:** Two `IntrinsicHeight` rows of two tiles each, instead of a `GridView` with `childAspectRatio: 1.6`.
- **Why:** [Certain] A fixed ratio gives every tile the same height, so the Location tile overflowed by 9.3 px on a real phone. GPS coordinates wrap to two lines, and a large system font makes it worse. Content-sized rows grow to fit.
- **Rejected:** Lowering the ratio to a smaller number. [Likely] It hides this overflow but breaks again with larger fonts or longer text.
- **Cost:** `IntrinsicHeight` does extra layout work. Negligible for four tiles.

## D20. Foreground service keeps the app alive in the background (extends D9)
- **Chosen:** `flutter_foreground_task` starts an Android foreground service (type `connectedDevice`) with a low-priority notification "ElderWatch is monitoring". It only keeps the process alive. The existing BLE code keeps running in the main isolate.
- **Why:** [Certain] Android kills background apps. Without this, BLE drops when the screen is off and fall alerts stop. Demo mode hides the problem because the app stays open.
- **Rejected:** A separate background isolate running its own BLE stack. [Likely] More code, two BLE owners, more bugs. Not needed to keep the process alive.
- **Cost:** A permanent notification while monitoring. Required by Android. Some battery use.
- **Limit:** [Guessing] Some phone brands (Oppo, Xiaomi, Vivo) still kill apps. Users must set battery to "Unrestricted" for ElderWatch. Untested on hardware.
- **Status:** Built and merged into `initial-scaffold`. Verified on 2026-12-14: the service starts and the "ElderWatch is monitoring" notification shows. NOT yet verified: that alerts still reach family with the screen locked for minutes (needs a second phone), and real BLE survival (needs the watch).
- **Manifest needs:** `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_CONNECTED_DEVICE` permissions, plus the `ForegroundService` `<service>` entry with `foregroundServiceType="connectedDevice"`.

## D21. Ask the user to turn Bluetooth on (system dialog plus banner)
- **Chosen:** The elder app watches the phone's Bluetooth state. If it is off, the app asks Android to show its own "Turn on Bluetooth?" dialog. If the user declines, a red banner with a "Turn on" button stays on the home screen. When Bluetooth comes on, scanning starts by itself.
- **Why:** [Certain] With Bluetooth off, the scan fails and the app looked fine while nothing worked. An elder cannot be expected to debug that.
- **Rejected:** Turning Bluetooth on silently. [Certain] Android 13+ does not allow apps to do that. The system dialog is the allowed way.
- **Not covered:** Demo mode ignores Bluetooth, so this cannot be tested without a phone-side toggle during a real session. [Guessing] Needs a check with the real watch.
- **Status:** Written without compiling. On branch `bluetooth-prompt` until tested.

## D22. Emergency information panel (medical ID and contacts)
- **Chosen:** A screen in the elder app: name, blood group, conditions, allergies, medications, notes, and up to 3 contacts with a call button. Stored in the phone's local storage (`SharedPreferences`) only.
- **Why local only:** [Certain] It is health data. Keeping it off the cloud means no new privacy risk and no change to `firestore.rules`. A product would need consent and DPDP Act review before syncing it.
- **Rejected for now:**
  - Syncing to the family app through Firestore. [Likely] Easy to add later, but it puts medical data on a third party. Waiting for the team's decision.
  - Showing it on the watch screen. Needs a display that is not in the parts list. See "Planned" below.
- **Call button:** opens the dialer with the number filled in. The user still presses call. No phone permission needed.
- **Status:** Written without compiling. On branch `emergency-info`.

## D23. Location opens in Google Maps instead of showing raw numbers
- **Chosen:** The Location tile is tappable on both the elder and family screens. It opens `https://www.google.com/maps/search/?api=1&query=<lat>,<lon>` through `url_launcher`.
- **Why:** [Certain] Raw coordinates mean nothing to family. The link needs no API key and no billing, so it keeps cost at zero.
- **Rejected:** An embedded Google Maps preview. [Certain] The Maps SDK needs an API key with a billing account (a card). That breaks the zero-cost rule.
- **Possible later:** An in-app preview with `flutter_map` and OpenStreetMap tiles. Free, no key. [Guessing] Fine for a prototype; heavy use would break OSM's tile policy.
- **Status:** Written without compiling. On branch `emergency-info`.

## D24. Planned requirements (not built yet, waiting on team confirmation)
- **New readings:** SpO2, step count (from the accelerometer), BPM (exists), possibly more. The team will confirm the full list.
- **Emergency info and contact on the watch screen.**
- **All hardware is I2C** (team statement). Checked against the parts list:
  - [Certain] NEO-6M GPS modules talk over serial (UART), not I2C.
  - [Likely] The "Dr Trust" temperature device is a finished consumer thermometer. It has no I2C interface. A real I2C chip is needed (for example MAX30205 or MLX90614).
  - [Certain] A contact (worn) sensor is usually one digital pin, not I2C.
  - [Certain] The watch has no screen in the parts list. An I2C OLED (for example SSD1306) would be needed for the emergency display.
  - [Likely] The addresses of MAX30102 (0x57), MPU6050 (0x68), MAX30205 (0x48 range), SSD1306 (0x3C) do not clash.
- **Protocol impact:** [Certain] Steps (and any new field) change the vitals packet. That needs version 2 of the packet, an update to `docs/BLE_PROTOCOL.md`, firmware and app together. The packet has a free SpO2 field already.
- **Emergency info to the watch:** [Likely] Sent from the phone over a new BLE write, saved in the ESP32's flash, drawn on the OLED. Needs the display first.
- **Step counting:** [Likely] Software peak detection on accelerometer data. Approximate, not medical grade.
- **SpO2 on the wrist:** [Likely] MAX30102 can compute it, but wrist readings are less accurate than a fingertip. Say so in the viva.

## D25. In-app location preview with OpenStreetMap (free)
- **Chosen:** A 200 px map card under the vitals on the elder and family screens, using `flutter_map` with OpenStreetMap tiles. Tapping it opens Google Maps (D23). Shown only when the watch has a GPS fix.
- **Why:** [Certain] No API key, no billing, no card. Family sees the place without leaving the app.
- **Rejected:** Google Maps SDK. [Certain] Needs an API key tied to a billing account.
- **Limits:** [Likely] OpenStreetMap's public tile server is for light use. A product needs its own tile provider. [Certain] The map needs internet on the phone. The credit line "© OpenStreetMap contributors" must stay visible (licence).
- **Package versions:** `flutter_map ^7.0.2` and `latlong2 ^0.9.1` are unverified. If `pub get` rejects them or the API differs, adjust.
- **Status:** Written without compiling. On branch `osm-map` (built on `emergency-info`).

## D26. Interactive map: inline card plus full-screen page
- **Chosen:** The map card (D25) is now interactive. Inline: pinch to zoom, two-finger move, double-tap zoom, +/- buttons, and a full-screen button. Full screen: one-finger drag, pinch, double-tap, +/- , recenter, and an "open in Google Maps" button in the top bar.
- **Why no one-finger drag inline:** [Certain] The card sits inside a scrolling page. One-finger drag would fight with page scroll and trap the user on the map. Full screen has no scroll, so full gestures are safe there.
- **Changed from D25:** Tapping the card no longer opens Google Maps directly. Google Maps is now one button inside full screen (D23 still holds as the fallback).
- **Why not Google Maps SDK:** unchanged, needs a billing account (D23).
- **Cost:** [Certain] Still zero. Same OSM tiles. [Likely] More panning means more tile requests. Fine for a prototype; OSM's public server is not for heavy use.
- **Pin fix:** marker anchored at its tip (`Alignment.topCenter`) so the point sits on the real coordinate.
- **Status:** Written without compiling. On branch `osm-map-interactive` (built on `osm-map`).

## D27. Packet v2: step count added; tracked variables confirmed
- **Tracked list (confirmed by AP):** heart rate (BPM), SpO2, body temperature, fall detection, step counter.
- **Chosen:** Vitals packet v2 is 19 bytes. New field: `steps` (u16, offset 17). Version byte is 2. The app still parses v1 (17 bytes) so an older watch build does not break it. Steps show as `--` on a v1 watch.
- **Why u16:** [Certain] 65535 steps covers a day. It wraps; the app shows the raw value. Reset is "since watch boot", not "since midnight". The watch has no clock, so a true daily count needs the phone to compute differences. [Likely] A later step: phone stores the first value of the day.
- **Why only one new field:** [Certain] HR, SpO2, temperature and fall were already in v1 (SpO2 byte existed, fall is a flag plus an alert). Only steps was missing.
- **Step counting method:** software peak detection on accelerometer magnitude. Slow average removes gravity. A rise of 0.12 g above it counts one step, at least 300 ms apart. [Likely] Approximate. Over- or under-counts on arm swing, shaking and slow walking. Not medical grade. Say so in the viva.
- **SpO2 status:** [Certain] The packet field and both UI tiles exist. The firmware still sends 0 (shown as `--`). The MAX30102 SpO2 calculation is not written. [Guessing] Needs the SparkFun algorithm on a red/IR buffer. Wrist readings are unreliable. Teammates decide whether to attempt it.
- **Temperature status:** [Certain] Firmware is still a stub returning "no reading" until the sensor is confirmed (D12, D24).
- **Cloud:** `steps` added to the live document and to `firestore.rules` allowed keys. [Certain] Rules must be republished or family writes of the live doc will be rejected. Steps are fitness data, low sensitivity.
- **Demo mode:** now sends fake SpO2 (about 96%) and rising steps so the new tiles can be tested without hardware.
- **Status:** Written without compiling. On branch `packet-v2` (built on `osm-map-interactive`).

## D28. Elder profile and connected-family list
- **Chosen:** (1) Elder profile = name, age, optional phone, initials avatar. Saved on the elder phone and published to Firestore `rooms/<token>/profile/main` so paired family sees it. (2) Each family phone registers itself at `rooms/<token>/members/<id>` with a name and a "last seen" time. The elder and the other family phones list them.
- **Medical data is still NOT shared (D22 holds).** Name, age and phone are low sensitivity and family needs them. Blood group, conditions, medicines stay on the elder phone. [Certain] The profile screen says so.
- **Why no photo:** [Certain] A photo needs Firebase Storage. That is a paid-plan risk and more personal data. Initials avatar instead.
- **Why a random member id:** [Certain] There are no accounts. Each phone makes an 8-byte random id once. It is not a login. [Likely] Anyone with the pairing QR can register as a member, so the list shows who joined with the code, not who is verified. Say this in the viva.
- **"Last seen":** updated each time the family app opens. Not a live presence indicator. [Certain] No background loop, so no extra Firestore writes.
- **Removing one person:** [Certain] Not supported. D15 forbids client deletes. The only way is "New code (unpair all)". The screen says so. [Guessing] A per-person kick needs a server or per-person tokens.
- **After "New code":** the app republishes the profile under the new token on start, so family who rescan still see it.
- **Rules change:** collections `profile` and `members` added; `members` can be listed; keys `name`, `age`, `phone` added. [Certain] Rules must be republished.
- **Privacy note:** [Likely] Name, age and phone on a third-party database are personal data under India's DPDP Act. Fine for a prototype with consent from the elder (the screen states what is shared). A product needs a privacy policy and a consent record.
- **Status:** Written without compiling. On branch `profile-family` (built on `packet-v2`).

## D29. Demo mode: kept in the code, switched off for real-hardware builds
- **Chosen:** A build flag `DEMO_ENABLED` (default `true` while hardware is not ready). When the team's hardware works, build with `--dart-define=DEMO_ENABLED=false`. The demo buttons then disappear and `startDemo()` does nothing. The app shows only real watch data.
- **Why a flag, not deleting the code:** [Certain] AP wants the demo kept for debugging later. A build flag keeps it one switch away and cannot leave fake data in a release by accident, as long as the release command includes the flag.
- **Risk:** [Certain] Forgetting the flag ships a demo button. The release command in the README must include it.
- **Release command (hardware ready):** add `--dart-define=DEMO_ENABLED=false` to the `flutter build apk` line.

## D30. Medical information shared with paired family (reverses D22's "local only")
- **Chosen:** Emergency information (blood group, conditions, allergies, medications, notes, contacts) is saved on the phone and also written to Firestore `rooms/<token>/medical/main`. Paired family sees it on their Profile page, with call buttons.
- **Why changed:** AP decided family must see it. [Certain] This is AP's requirement, not a technical need.
- **Risks, stated plainly:** [Certain] Anyone who holds the pairing token can read it. The QR code is the only lock. Health data is sensitive personal data under India's DPDP Act. [Likely] Acceptable for a college prototype with the elder's consent. A product needs consent records, a privacy policy and real accounts.
- **Consent:** The emergency screen now says the data is shared with paired family.
- **Limit:** The elder cannot hide it per person. "New code (unpair all)" is the only revoke (D28).
- **Rules:** collection `medical` and its field names added. Rules must be republished.

## D31. Family must enter a name to connect
- **Chosen:** After scanning the QR, a dialog asks for a name (at least 2 letters). Cancel means not connected. A phone that has no name (older install) sees a name screen and does not connect or register until it has one.
- **Server check:** the rules reject a `members` write with a name shorter than 2 characters.
- **Honest limit:** [Certain] This does not stop reading data. Anyone with the token can still read Firestore directly, because there are no accounts. The name gate is a rule of the app, not a security lock. Say this in the viva.

## D32. Battery levels shared with family
- **Phone battery:** read with `battery_plus` (cached 60 s) and added to the live document as `phoneBattery`. Shown to family as "Elder phone battery" and to the elder as "Phone battery". [Certain] No permission needed on Android.
- **Watch battery:** the packet field exists (`battery`, 255 = unknown). [Certain] The firmware sends 255 because no fuel gauge or battery divider is in the parts list. The tile shows `--` until hardware teammates wire the battery voltage to an ADC pin (voltage divider) and report a percentage. [Likely] A rough percentage from voltage is good enough for a prototype.
- **Not done:** low-battery alerts. [Guessing] A good next step: alert family below 15%.
- **Package version:** `battery_plus ^6.0.0` is unverified. If `pub get` rejects it, adjust.
- **Status (D28-D32):** Written without compiling. On branch `medical-battery-name` (built on `profile-family`).

## D33. CareWatch visual theme (from the Stitch design)
- **Chosen:** The app theme now comes from the Stitch export `flutter_design_tokens.md`: light and dark colour schemes, amber warning colours (as a theme extension), a type scale, 16 dp cards, 12 dp buttons and fields, 48 dp minimum tap targets. File: `app/lib/theme/carewatch_theme.dart`. The app follows the phone's light/dark setting.
- **What the export contained:** [Certain] Tokens only (colours, text styles, spacing). No screen layouts. So this changes how every screen looks, but not where things sit. A new layout would need screenshots or a layout spec.
- **Fonts:** Libre Franklin (headings), Source Sans 3 (text), Source Code Pro (GPS coordinates), loaded with `google_fonts`. [Certain] The fonts download once, then are cached. Offline on the very first run the system font is used. Nothing breaks. Free, no key.
- **Status colours:** Hard-coded red/green/orange replaced by theme colours: connected = primary, searching = warning, lost or stale = error, idle = outline. [Certain] This keeps contrast correct in dark mode.
- **Rejected:** Bundling the font files in the app. [Likely] Better for a product (works offline, no runtime download) but I cannot download them in my sandbox. Easy later: put the .ttf files in `assets/fonts` and list them in `pubspec.yaml`.
- **Package version:** `google_fonts ^6.2.1` unverified. If `pub get` rejects it, adjust.
- **Status:** Written without compiling. On branch `carewatch-theme` (built on `medical-battery-name`).

## D34. UI rebuilt on the CareWatch design; theme switch added
- **Why:** AP asked to replace the UI with the Stitch design completely, and reported there was no way to change theme (the phone was set to dark).
- **What the design file gave:** [Certain] Tokens only (colours, type, spacing, radii, tap targets). It had no screen layouts. The screen layouts here are my reading of the brief given to Stitch (elder home, family home, role picker, fall banner, colour-coded alerts, 4 vital tiles, location and map, profile links). [Certain] So they follow the tokens but are not copies of Stitch screens. If Stitch screens exist, screenshots would let me match them.
- **Theme switch:** A brightness button in the top bar opens Phone / Light / Dark. Saved on the phone. Default follows the phone's setting.
- **New shared widgets:** `VitalTile` (icon, label, big value), `InfoChip` (connection, worn, batteries), `StatusBanner` (fall, Bluetooth off), `AlertTile` (colour by severity), `ThemeButton`. They replace the two duplicated tile classes.
- **Alert colours:** red = fall, high or low heart rate; amber = fever, watch removed, out of range. Colour comes from the theme, not hard-coded, so dark mode keeps contrast.
- **Fall banner:** shown at the top on both screens for a fall flag or a recent fall alert (2 min elder, 10 min family).
- **Behaviour unchanged:** No data, pairing, rules or Firestore changes. Same screens reached the same way.
- **Status:** Written without compiling. On branch `carewatch-theme`.

## D35. UI follows the Stitch screens (7 HTML files)
- **What AP supplied:** Stitch exports for Role picker, Elder home, Family home, Emergency info, Full-screen map, QR pairing, Alert history. [Certain] These replace my earlier guessed layouts (D34). The screens in the app now follow them.
- **Matched:** role picker cards; elder home order (connection banner, red fall banner with "Call help" and "I'm okay", prominent Emergency info card, 2x2 vitals with coloured icons, location card with map and "Open full-screen map", settings list); family home (name and worn badge, last-updated and batteries, vitals, heart-rate chart with range and latest value, recent alerts with View all, location card, bottom bar); emergency info read view (blood group card, allergy chips, medicine list, contacts with Call); full-screen map (floating Back and theme buttons, zoom and recenter, bottom location card); QR pairing; alert history with All / Critical / Warning filters.
- **Deliberately different:**
  - Backup 6-digit pairing code: [Certain] rejected. The real token is 128 bits. A 6-digit code has 1 million values and could be guessed. Not added.
  - Street address ("1420 Oakwood Ave"): not added. [Certain] It needs reverse geocoding (a network service with usage limits). The card shows coordinates.
  - "Family will be notified in 20 seconds": [Certain] the app alerts family immediately. The banner says "Family has been alerted."
  - Alert history shows only the last hour. [Certain] The database overwrites old alerts (D15). Days of history would need a bigger database.
  - Family bottom bar has four tabs (Overview, Alerts, Medicines, Profile) instead of three. The design's "Pair watch" tab has no use after joining.
  - Theme button offers Phone / Light / Dark, not just a toggle.
  - Pairing QR lives in the elder's Settings. "Switch to Family mode" asks first, because it returns the phone to the first screen.
  - Footer claim "WCAG AA, 48dp targets" on the role picker was dropped. [Likely] The tokens aim for it but nobody measured the app.
  - Emergency info "medicines" stays a free-text list for paramedics. It is separate from the reminders below.

## D36. Medicine reminders (elder and family can both see and edit)
- **Chosen:** A list of medicines, each with a name, dose, note, and daily times. Stored in Firestore `rooms/<token>/meds/main` (one document, overwritten) and cached on the phone. Elder and family phones show the same list. Both can add, edit or delete.
- **Who rings:** [Certain] Only the elder phone. It schedules a local notification for every dose in the next 14 days and re-plans every 6 hours and whenever the list changes. Works with no internet once the phone has the list.
- **Why local notifications, not push:** free, no server, works offline. Same cost rule as the rest of the app.
- **Limits:**
  - [Certain] Inexact alarms: Android may deliver a reminder a few minutes late in battery saver. Exact alarms need a special permission.
  - [Likely] Daily times only. No "weekdays only", no pause. A next step if needed.
  - [Certain] No "taken / missed" tracking, and family is not alerted about a missed dose. That needs a tap-to-confirm on the elder phone and a missed-dose rule. Not built.
  - [Certain] After a phone reboot, Android restores the pending reminders (boot receiver added). The next app launch re-plans them anyway.
- **Rules:** collection `meds` and key `items` added. Rules must be republished.
- **Health data note:** [Likely] A medicine list is health data. It is on the same footing as D30: anyone with the pairing token can read it.
- **Android changes:** `RECEIVE_BOOT_COMPLETED` permission and two receivers in `AndroidManifest.xml` (needed for scheduled notifications). `timezone` added as an explicit dependency (already used by the notification plugin).
- **Package check:** `zonedSchedule` arguments follow `flutter_local_notifications` 17.x. If the build rejects `uiLocalNotificationDateInterpretation` or `androidScheduleMode`, adjust for the installed version.
- **Status (D35-D36):** Written without compiling. On branch `stitch-ui-meds` (built on `carewatch-theme`).

## D37 — Missed-dose alert to family
- Rule: a dose not marked "Taken" within 30 minutes of its time raises a `missedDose` alert (push + Firestore alert doc) to family. Reason: AP asked that family be told; 30 min avoids false alarms from a slow tap.
- Only the elder phone detects (one detector = no duplicate pushes). Checked every minute and on each sync.
- Window: doses up to 6 h late only. Reason: a phone switched on at night must not fire alerts for the morning.
- Doses due before the medicine was added or last edited (`updatedAt`) are never reported. Reason: adding a medicine at 3 pm must not flag its 8 am slot.
- "Taken" is shared via `meds/main.taken` (keys `date|id|minutes`, today only). Elder or family can tap it. Writes use merge so a family edit cannot erase `taken`.
- Alert sent once per dose (`missed_<token>` kept locally). Alert doc id carries a label hash so two missed doses at the same minute do not overwrite.
- Limits (state in viva): phone off or app killed = no detection; grace is fixed; daily schedule only; "Taken" is self-reported, not verified.

## D38 — Pass services into pushed routes
- Bug: Medicine reminders screen (pushed route) could not find MedicationService. Routes sit under the Navigator, above the providers created in `_ElderRoot`.
- Fix: elder `_push` re-provides MedicationService and WatchService with `.value` (same instances, no duplicates). Family uses a tab, not a route, so it was unaffected.
