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
- Family alerts: Telegram bot (free). Written, untested. To enable:
  1. In Telegram, message @BotFather, send `/newbot`, copy the token.
  2. Create a family group, add the bot, send any message in the group.
  3. Open `https://api.telegram.org/bot<TOKEN>/getUpdates` and copy the `chat.id` (negative for groups).
  4. Run: `flutter run --dart-define=TG_BOT_TOKEN=<token> --dart-define=TG_CHAT_ID=<id>`
  Without these, alerts stay on the elder's phone only.
- Android foreground service (background monitoring): not built. Do after the first successful on-device test.
- Temperature sensor: stub until the exact part is confirmed.

Start with `app/ANDROID_SETUP.md`, then flash the sketch.
