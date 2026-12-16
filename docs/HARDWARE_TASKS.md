# Hardware and firmware tasks (for the teammates building the watch)

The app side is done and tested in demo mode only. It has never talked to a real watch.
Hand the prompt below to Claude (with repo access) or follow it yourself.
Fill in the blanks with the exact part names first.

```
I'm on a college team building a prototype smart watch for elderly people.
ESP32 watch + Android app. I need you to own the hardware and firmware side.

REPO (private, branch initial-scaffold): github.com/aadi36-9/Smart-Watch-For-Elderly-People-
Read these first, fully:
- docs/DECISIONS.md (every design choice, with reasons and rejected options)
- docs/BLE_PROTOCOL.md (the packet layout. The app depends on it byte for byte)
- firmware/elderwatch/elderwatch.ino (the existing firmware: never run on real hardware)

THE APP SIDE IS DONE. Do not change the app. The app (Flutter, Android) already
receives BLE vitals and alerts, sends push alerts to family, and has a demo mode.
It has never talked to a real watch. Your job is to make the firmware real.

OUR PARTS (fill in exact models; the code assumes these, see DECISIONS D12):
- Board: ESP32 (exact model: ____)
- GPS: NEO-6M (confirm: ____)
- Heart rate: MAX30102 (confirm: ____)
- Accelerometer: MPU6050 (confirm: ____)
- Temperature: Dr Trust sensor (exact part: ____). Firmware only has a stub returning NAN
- Contact / worn sensor: ____ (code assumes pin HIGH when worn)
- Buzzer, battery: ____

TASKS, in this order:
1. Install the ESP32 board package and libraries: NimBLE-Arduino 1.4.x (NOT 2.x),
   TinyGPSPlus, SparkFun MAX3010x. Compile the firmware. Fix errors.
2. Fix the pin definitions at the top of the .ino to match our wiring.
3. Test each sensor ALONE with Serial output before testing together:
   I2C scan, accelerometer, heart rate, GPS fix (outdoors), contact sensor, buzzer.
4. Implement readTemperatureC() for our real temperature sensor.
5. Check BLE with the nRF Connect app BEFORE using our app:
   - Device advertises as "ElderWatch" with the service UUID in the code.
   - Vitals characteristic notifies; bytes match docs/BLE_PROTOCOL.md exactly.
6. Then connect with our app (I'll give you the APK). Confirm vitals, buzz test,
   fall alert, and the "phone left behind" buzz after 20 s of lost link.
7. Tune fall detection (impact > 2.5 g then stillness) with real falls onto a
   mattress. Report the real numbers.
8. Power: cut GPS power with a transistor/MOSFET switch if possible. Measure current.

RULES:
- Never change the BLE packet layout or UUIDs without updating docs/BLE_PROTOCOL.md
  AND telling me, because the app must change too.
- Cost goal: minimum money. No paid services, no credit cards.
- Record the reason behind every design choice in docs/DECISIONS.md (new D-number).
  I must be able to explain each in a viva.
- Never commit secrets or keys.
- Tag claims [Certain], [Likely] or [Guessing]. Short sentences. Disagree with me
  when I'm wrong.
- When something fails, paste the first error block and say what you already tried.

Start by listing what you still need from me before you touch any code.
```

## Update 2026-12-15: new requirements for the firmware side
Add these to the prompt above before sending it (details and reasons: DECISIONS D22-D24).
- Read SpO2, BPM, step count (accelerometer) and any other variables the team confirms.
- Show emergency information and a contact on the watch screen.
- All parts are meant to be I2C. Check this part by part:
  - NEO-6M GPS is usually UART, not I2C. Use serial pins, or buy a GPS module with I2C (u-blox M8 family).
  - The Dr Trust thermometer is a finished consumer device. Use an I2C chip (MAX30205 or MLX90614) instead.
  - The contact sensor is normally one digital pin.
  - There is no display in the parts list. Add an I2C OLED (for example SSD1306, address 0x3C).
- Any new field in the vitals packet needs packet version 2. Update docs/BLE_PROTOCOL.md and tell the app owner before changing firmware.
- Run an I2C scan first. Write down every address and confirm no clashes.

## Watch battery level (new)
- Wire the battery voltage to an ESP32 ADC pin through a 2 x 100 kΩ voltage divider.
- Send a percentage (0-100) in the `battery` byte of the vitals packet. 255 means unknown (current firmware).
- Rough mapping is fine: 4.2 V = 100 %, 3.3 V = 0 %.
