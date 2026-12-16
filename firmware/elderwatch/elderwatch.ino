/*
 * ElderWatch firmware (ESP32, Arduino core)
 * Libraries (Library Manager):
 *   - NimBLE-Arduino 1.4.x        (NOT 2.x, API differs)
 *   - TinyGPSPlus
 *   - SparkFun MAX3010x Pulse and Proximity Sensor Library
 * See docs/DECISIONS.md (D12) for sensor assumptions. Pins below are placeholders: match your wiring.
 */
#include <Wire.h>
#include <math.h>
#include <NimBLEDevice.h>
#include <TinyGPSPlus.h>
#include "MAX30105.h"
#include "heartRate.h"

// ---------- Pins ----------
#define PIN_SDA 21
#define PIN_SCL 22
#define PIN_GPS_RX 16      // ESP32 RX2  <- GPS TX
#define PIN_GPS_TX 17      // ESP32 TX2  -> GPS RX
#define PIN_BUZZER 25
#define PIN_CONTACT 27     // ASSUMPTION: HIGH when watch is worn

// ---------- Tunables (see docs/DECISIONS.md D7, D13) ----------
#define FALL_IMPACT_G 2.5f
#define FALL_STILL_DEV_G 0.25f
#define FALL_STILL_MS 2000
#define HR_HIGH 120
#define HR_LOW 45
#define HR_SUSTAIN_MS 30000UL
#define FEVER_C 38.0f
#define ALERT_COOLDOWN_MS 300000UL
#define LINK_LOST_BUZZ_MS 20000UL
#define VITALS_PERIOD_MS 2000UL
#define VITALS_PERIOD_IDLE_MS 10000UL  // watch not worn: nothing to measure, send less

// ---------- BLE UUIDs (must match app/lib/ble/ble_uuids.dart) ----------
#define SVC_UUID "7d1e0001-5a3c-4b7e-9c11-2f6a8b0d4e01"
#define VIT_UUID "7d1e0002-5a3c-4b7e-9c11-2f6a8b0d4e01"
#define ALT_UUID "7d1e0003-5a3c-4b7e-9c11-2f6a8b0d4e01"
#define CMD_UUID "7d1e0004-5a3c-4b7e-9c11-2f6a8b0d4e01"

enum AlertType : uint8_t { A_FALL = 1, A_HR_HIGH = 2, A_HR_LOW = 3, A_FEVER = 4, A_REMOVED = 5 };

struct __attribute__((packed)) VitalsPacket {
  uint8_t ver;
  uint8_t flags;
  uint8_t hr;
  uint8_t spo2;
  int16_t tempX100;
  int32_t lat;
  int32_t lon;
  uint8_t battery;
  uint16_t seq;
  uint16_t steps;  // v2: steps since boot, wraps at 65535
};  // 19 bytes
static_assert(sizeof(VitalsPacket) == 19, "VitalsPacket must be 19 bytes");

struct __attribute__((packed)) AlertPacket {
  uint8_t type;
  uint16_t value;
};  // 3 bytes

// ---------- Globals ----------
MAX30105 hrSensor;
TinyGPSPlus gps;
NimBLECharacteristic *vitalsChar, *alertChar;
volatile bool bleConnected = false;
bool everConnected = false;
unsigned long disconnectedSince = 0;

// heart rate
float bpmAvg = 0;
unsigned long lastBeatMs = 0;
float bpmRing[4] = {0, 0, 0, 0};
uint8_t bpmIdx = 0;

// fall
enum FallState { F_IDLE, F_WATCH_STILL };
FallState fallState = F_IDLE;
unsigned long fallStageStart = 0;
float fallMaxDev = 0;
unsigned long fallActiveUntil = 0;

// alerts
bool alertPending = false;
AlertPacket pendingAlert;
unsigned long lastAlertAt[6] = {0};
unsigned long hrHighSince = 0, hrLowSince = 0;
bool wasWorn = true;

// buzzer (non-blocking)
unsigned long buzzUntil = 0;
unsigned long lastLinkBuzz = 0;

bool hrAsleep = false;
unsigned long vitalsPeriod = VITALS_PERIOD_MS;
uint16_t seqNo = 0;
unsigned long lastVitalsMs = 0;
unsigned long lastImuMs = 0;

// ---------- Temperature (STUB: sensor not confirmed, see D12) ----------
// Return NAN until the real sensor is known.
float readTemperatureC() { return NAN; }

// ---------- MPU6050 (ASSUMPTION: I2C 0x68) ----------
#define MPU_ADDR 0x68
bool imuOk = false;
void imuInit() {
  Wire.beginTransmission(MPU_ADDR); Wire.write(0x6B); Wire.write(0x00); imuOk = (Wire.endTransmission() == 0);
  Wire.beginTransmission(MPU_ADDR); Wire.write(0x1C); Wire.write(0x10); Wire.endTransmission();  // +/-8g
}
bool readAccelG(float &g) {
  if (!imuOk) return false;
  Wire.beginTransmission(MPU_ADDR); Wire.write(0x3B);
  if (Wire.endTransmission(false) != 0) return false;
  if (Wire.requestFrom(MPU_ADDR, 6) != 6) return false;
  int16_t ax = (Wire.read() << 8) | Wire.read();
  int16_t ay = (Wire.read() << 8) | Wire.read();
  int16_t az = (Wire.read() << 8) | Wire.read();
  const float s = 4096.0f;  // LSB/g at +/-8g
  float x = ax / s, y = ay / s, z = az / s;
  g = sqrtf(x * x + y * y + z * z);
  return true;
}

// ---------- Buzzer ----------
void buzz(unsigned long ms) { buzzUntil = millis() + ms; digitalWrite(PIN_BUZZER, HIGH); }

// ---------- Alerts ----------
void raiseAlert(AlertType t, uint16_t value) {
  unsigned long now = millis();
  if (lastAlertAt[t] != 0 && now - lastAlertAt[t] < ALERT_COOLDOWN_MS) return;
  lastAlertAt[t] = now;
  pendingAlert = {(uint8_t)t, value};
  alertPending = true;
  buzz(1500);
}
void flushAlert() {
  if (alertPending && bleConnected) {
    alertChar->setValue((uint8_t *)&pendingAlert, sizeof(pendingAlert));
    alertChar->notify();
    alertPending = false;
  }
}

// ---------- BLE callbacks ----------
class ServerCB : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer *s, ble_gap_conn_desc *desc) {
    bleConnected = true; everConnected = true;
    // Power: 30-60 ms interval, radio may skip 4 events when idle, 4 s supervision timeout.
    // Android may override these. (D16)
    s->updateConnParams(desc->conn_handle, 24, 48, 4, 400);
  }
  void onDisconnect(NimBLEServer *s) {
    bleConnected = false; disconnectedSince = millis();
    NimBLEDevice::startAdvertising();
  }
};
class CmdCB : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic *c) {
    std::string v = c->getValue();
    if (v.empty()) return;
    if (v[0] == 0x01) buzz(800);
    if (v[0] == 0x02) { buzzUntil = 0; digitalWrite(PIN_BUZZER, LOW); }
  }
};

// ---------- Sensors ----------
void updateHeartRate() {
  long ir = hrSensor.getIR();
  if (ir < 50000) { bpmAvg = 0; return; }  // no finger/skin contact
  if (checkForBeat(ir)) {
    unsigned long now = millis();
    if (lastBeatMs != 0) {
      float inst = 60000.0f / (now - lastBeatMs);
      if (inst > 30 && inst < 220) {
        bpmRing[bpmIdx++ % 4] = inst;
        float sum = 0; uint8_t n = 0;
        for (uint8_t i = 0; i < 4; i++) if (bpmRing[i] > 0) { sum += bpmRing[i]; n++; }
        bpmAvg = n ? sum / n : 0;
      }
    }
    lastBeatMs = now;
  }
  if (lastBeatMs && millis() - lastBeatMs > 5000) bpmAvg = 0;  // stale
}

// ---------- Step counter (approximate, software peak detection, D27) ----------
uint16_t stepCount = 0;
float stepAvg = 1.0f;          // slow average of |a| in g (gravity baseline)
bool stepAbove = false;
unsigned long lastStepMs = 0;
#define STEP_RISE_G 0.12f      // must rise this far above baseline to count
#define STEP_MIN_GAP_MS 300    // max ~3.3 steps/s, rejects jitter
void updateSteps(float g, unsigned long now) {
  stepAvg += 0.02f * (g - stepAvg);
  bool above = (g - stepAvg) > STEP_RISE_G;
  if (above && !stepAbove && now - lastStepMs > STEP_MIN_GAP_MS) { stepCount++; lastStepMs = now; }
  stepAbove = above;
}

void updateFall() {
  float g;
  if (!readAccelG(g)) return;
  unsigned long now = millis();
  updateSteps(g, now);
  if (fallState == F_IDLE) {
    if (g > FALL_IMPACT_G) { fallState = F_WATCH_STILL; fallStageStart = now; fallMaxDev = 0; }
  } else {
    fallMaxDev = fmaxf(fallMaxDev, fabsf(g - 1.0f));
    if (now - fallStageStart >= FALL_STILL_MS) {
      if (fallMaxDev < FALL_STILL_DEV_G) { raiseAlert(A_FALL, 0); fallActiveUntil = now + 60000UL; }
      fallState = F_IDLE;
    }
  }
}

void checkAlerts(bool worn, float tempC) {
  unsigned long now = millis();
  int hr = (int)(bpmAvg + 0.5f);
  if (worn && hr > 0) {
    if (hr > HR_HIGH) { if (!hrHighSince) hrHighSince = now; if (now - hrHighSince > HR_SUSTAIN_MS) raiseAlert(A_HR_HIGH, hr); }
    else hrHighSince = 0;
    if (hr < HR_LOW) { if (!hrLowSince) hrLowSince = now; if (now - hrLowSince > HR_SUSTAIN_MS) raiseAlert(A_HR_LOW, hr); }
    else hrLowSince = 0;
  } else { hrHighSince = hrLowSince = 0; }
  if (worn && !isnan(tempC) && tempC >= FEVER_C) raiseAlert(A_FEVER, (uint16_t)(tempC * 10));
  if (wasWorn && !worn) raiseAlert(A_REMOVED, 0);
  wasWorn = worn;
}

void sendVitals(bool worn, float tempC) {
  VitalsPacket p;
  p.ver = 2;
  p.flags = (worn ? 1 : 0) | (gps.location.isValid() ? 2 : 0) | (millis() < fallActiveUntil ? 4 : 0);
  p.hr = (uint8_t)(bpmAvg + 0.5f);
  p.spo2 = 0;
  p.tempX100 = isnan(tempC) ? (int16_t)-32768 : (int16_t)(tempC * 100);
  p.lat = gps.location.isValid() ? (int32_t)(gps.location.lat() * 1e6) : 0;
  p.lon = gps.location.isValid() ? (int32_t)(gps.location.lng() * 1e6) : 0;
  p.battery = 255;  // no fuel gauge specified
  p.seq = seqNo++;
  p.steps = stepCount;
  vitalsChar->setValue((uint8_t *)&p, sizeof(p));
  if (bleConnected) vitalsChar->notify();
}

void setup() {
  setCpuFrequencyMhz(80);  // Power: 80 MHz is the lowest speed that keeps BLE working (D16)
  Serial.begin(115200);
  pinMode(PIN_BUZZER, OUTPUT); digitalWrite(PIN_BUZZER, LOW);
  pinMode(PIN_CONTACT, INPUT);
  wasWorn = (digitalRead(PIN_CONTACT) == HIGH);  // else booting off-wrist fires a false 'removed' alert
  Wire.begin(PIN_SDA, PIN_SCL);
  Serial2.begin(9600, SERIAL_8N1, PIN_GPS_RX, PIN_GPS_TX);

  if (hrSensor.begin(Wire, I2C_SPEED_FAST)) {
    hrSensor.setup(0x1F, 4, 2, 400, 411, 4096);  // moderate LED power for wrist use
  } else Serial.println("MAX3010x not found");
  imuInit();
  if (!imuOk) Serial.println("Accelerometer not found");

  NimBLEDevice::init("ElderWatch");
  NimBLEServer *srv = NimBLEDevice::createServer();
  srv->setCallbacks(new ServerCB());
  NimBLEService *svc = srv->createService(SVC_UUID);
  vitalsChar = svc->createCharacteristic(VIT_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  alertChar = svc->createCharacteristic(ALT_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  NimBLECharacteristic *cmd = svc->createCharacteristic(CMD_UUID, NIMBLE_PROPERTY::WRITE);
  cmd->setCallbacks(new CmdCB());
  svc->start();
  NimBLEAdvertising *adv = NimBLEDevice::getAdvertising();
  adv->addServiceUUID(SVC_UUID);
  adv->start();
}

void loop() {
  unsigned long now = millis();

  while (Serial2.available()) gps.encode(Serial2.read());
  if (!hrAsleep) updateHeartRate();
  if (now - lastImuMs >= 20) { lastImuMs = now; updateFall(); }  // ~50 Hz

  if (buzzUntil && now >= buzzUntil) { buzzUntil = 0; digitalWrite(PIN_BUZZER, LOW); }

  // Phone left behind / out of range: buzz so the elder notices (D8)
  if (!bleConnected && everConnected && now - disconnectedSince > LINK_LOST_BUZZ_MS && now - lastLinkBuzz > 30000UL) {
    lastLinkBuzz = now; buzz(400);
  }

  if (now - lastVitalsMs >= vitalsPeriod) {
    lastVitalsMs = now;
    bool worn = digitalRead(PIN_CONTACT) == HIGH;
    // Power: heart sensor LEDs are a big draw. Switch them off when the watch is off the wrist.
    if (!worn && !hrAsleep) { hrSensor.shutDown(); hrAsleep = true; bpmAvg = 0; }
    else if (worn && hrAsleep) { hrSensor.wakeUp(); hrAsleep = false; }
    vitalsPeriod = worn ? VITALS_PERIOD_MS : VITALS_PERIOD_IDLE_MS;
    float t = readTemperatureC();
    checkAlerts(worn, t);
    sendVitals(worn, t);
  }
  flushAlert();
}
