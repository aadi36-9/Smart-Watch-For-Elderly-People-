# BLE protocol (watch ⇄ phone)

Device name: `ElderWatch`. All multi-byte values are little-endian.

## Service
`7d1e0001-5a3c-4b7e-9c11-2f6a8b0d4e01`

| Characteristic | UUID suffix | Properties | Payload |
|---|---|---|---|
| Vitals | `7d1e0002-5a3c-4b7e-9c11-2f6a8b0d4e01` | Read, Notify | 19 bytes (v2), 17 bytes (v1) |
| Alert | `7d1e0003-5a3c-4b7e-9c11-2f6a8b0d4e01` | Read, Notify | 3 bytes (below) |
| Command | `7d1e0004-5a3c-4b7e-9c11-2f6a8b0d4e01` | Write | 1 byte opcode |

## Vitals packet (v2: 19 bytes, sent every 2 s)
The app also accepts the old v1 packet (17 bytes, no steps).
| Offset | Type | Field | Notes |
|---|---|---|---|
| 0 | u8 | version | 2 (1 = old, no steps) |
| 1 | u8 | flags | bit0 worn, bit1 GPS fix, bit2 fall active |
| 2 | u8 | heart rate bpm | 0 = no reading |
| 3 | u8 | SpO2 % | 0 = not measured |
| 4 | i16 | temperature °C × 100 | -32768 = no reading |
| 6 | i32 | latitude × 1e6 | valid only if GPS fix |
| 10 | i32 | longitude × 1e6 | valid only if GPS fix |
| 14 | u8 | battery % | 255 = unknown |
| 15 | u16 | sequence number | wraps at 65535 |
| 17 | u16 | step count | since watch boot, wraps at 65535, v2 only |

## Alert packet (3 bytes)
| Offset | Type | Field |
|---|---|---|
| 0 | u8 | type |
| 1 | u16 | value (bpm, or °C × 10, else 0) |

Alert types: `1` fall, `2` heart rate high, `3` heart rate low, `4` fever, `5` watch removed.

The watch keeps the most recent unsent alert and resends it when the phone reconnects.

## Command opcodes (phone → watch)
- `0x01` buzz test
- `0x02` silence buzzer
