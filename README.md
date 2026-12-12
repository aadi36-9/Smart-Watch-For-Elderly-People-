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
- Cloud alerts to family phones: not built (`app/lib/services/cloud_sink.dart` is a placeholder).
- Android foreground service (background monitoring): not built.
- Temperature sensor: stub until the exact part is confirmed.

Start with `app/ANDROID_SETUP.md`, then flash the sketch.
