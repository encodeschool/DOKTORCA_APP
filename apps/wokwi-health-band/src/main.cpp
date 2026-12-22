#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <HTTPClient.h>
#include <MAX30105.h>
#include <NimBLEDevice.h>
#include <WiFi.h>
#include <Wire.h>
#include <heartRate.h>
#include <math.h>
#include <string.h>

#if __has_include("secrets.h")
#include "secrets.h"
#else
#include "secrets.example.h"
#endif

namespace {
// Pin mapping matches diagram.json supplied for this project.
constexpr uint8_t PIN_I2C_SDA = 21;
constexpr uint8_t PIN_I2C_SCL = 22;
constexpr uint8_t PIN_SOS_BUTTON = 13; // button to GND, INPUT_PULLUP
constexpr uint8_t PIN_STEP_BUTTON = 14; // button to GND, INPUT_PULLUP
constexpr uint8_t PIN_PULSE_POT = 34;   // ADC input only
constexpr uint8_t PIN_SOS_LED = 2;      // GPIO -> 220 ohm -> LED anode
constexpr uint8_t PIN_BUZZER = 27;

constexpr uint32_t SOS_HOLD_MS = 3000;
constexpr uint32_t BLE_SAMPLE_INTERVAL_MS = 2000;
constexpr uint32_t SERIAL_SAMPLE_INTERVAL_MS = 2000;
constexpr uint32_t API_UPLOAD_INTERVAL_MS = 60000;
constexpr uint32_t STEP_DEBOUNCE_MS = 280;
constexpr size_t HISTORY_CAPACITY = 60;
constexpr float STEP_DELTA_THRESHOLD = 1.8f;
constexpr float STEP_REARM_THRESHOLD = 0.7f;
constexpr char WIFI_SSID[] = "Wokwi-GUEST";
constexpr char WIFI_PASSWORD[] = "";

constexpr char BLE_NAME[] = "SALOMAT-BAND";
constexpr char UUID_SERVICE[] = "7b7e0001-8f4a-4c2b-9d31-6a5e7f100001";
constexpr char UUID_LIVE[] = "7b7e0002-8f4a-4c2b-9d31-6a5e7f100001";
constexpr char UUID_CONTROL[] = "7b7e0003-8f4a-4c2b-9d31-6a5e7f100001";
constexpr char UUID_HISTORY[] = "7b7e0004-8f4a-4c2b-9d31-6a5e7f100001";
constexpr char UUID_BATTERY[] = "7b7e0005-8f4a-4c2b-9d31-6a5e7f100001";
constexpr char UUID_INFO[] = "7b7e0006-8f4a-4c2b-9d31-6a5e7f100001";
constexpr char UUID_SOS[] = "7b7e0007-8f4a-4c2b-9d31-6a5e7f100001";

MAX30105 ppg;
Adafruit_MPU6050 imu;
bool ppgReady = false;
bool imuReady = false;
bool syntheticPulse = true;
bool sosTiming = false;
bool sosTriggered = false;
bool stepButtonPrevious = false;
bool stepArmed = true;
uint32_t sosPressedAt = 0;
uint32_t lastBeatAt = 0;
uint32_t lastStepAt = 0;
uint32_t lastBleAt = 0;
uint32_t lastSerialAt = 0;
uint32_t lastUploadAt = 0;
uint32_t stepsToday = 0;
float previousMagnitude = 9.81f;
int heartRateBpm = 72;
uint16_t sequenceNumber = 0;
int16_t accelXmg = 0, accelYmg = 0, accelZmg = 1000;

// Wire protocol v1: exactly 20 bytes, little-endian. Keep in sync with Dart.
#pragma pack(push, 1)
struct WearablePacketV1 {
  uint8_t version;
  uint16_t sequence;
  uint32_t uptimeMs;
  uint8_t heartRateBpm;
  uint32_t stepsToday;
  int16_t accelXmg;
  int16_t accelYmg;
  int16_t accelZmg;
  uint8_t batteryPercent;
  uint8_t flags; // bit0=MAX30102 detected, bit1=MPU6050 detected, bit2=synthetic HR
};
#pragma pack(pop)
static_assert(sizeof(WearablePacketV1) == 20, "Protocol v1 must be 20 bytes");

WearablePacketV1 history[HISTORY_CAPACITY] = {};
size_t historyWriteIndex = 0;
size_t historyCount = 0;
NimBLECharacteristic* liveChar = nullptr;
NimBLECharacteristic* historyChar = nullptr;
NimBLECharacteristic* batteryChar = nullptr;
NimBLECharacteristic* sosChar = nullptr;

void postMeasurement(const char* type, double value);

WearablePacketV1 makePacket() {
  WearablePacketV1 packet{};
  packet.version = 1;
  packet.sequence = ++sequenceNumber;
  packet.uptimeMs = millis();
  packet.heartRateBpm = static_cast<uint8_t>(constrain(heartRateBpm, 0, 255));
  packet.stepsToday = stepsToday;
  packet.accelXmg = accelXmg;
  packet.accelYmg = accelYmg;
  packet.accelZmg = accelZmg;
  packet.batteryPercent = 100; // Wokwi placeholder: no battery gauge is connected.
  packet.flags = (ppgReady ? 0x01 : 0) | (imuReady ? 0x02 : 0) |
                 (syntheticPulse ? 0x04 : 0);
  return packet;
}

void saveHistory(const WearablePacketV1& packet) {
  history[historyWriteIndex] = packet;
  historyWriteIndex = (historyWriteIndex + 1) % HISTORY_CAPACITY;
  if (historyCount < HISTORY_CAPACITY) ++historyCount;
}

void notifyLive(const WearablePacketV1& packet) {
  if (!liveChar) return;
  liveChar->setValue(reinterpret_cast<const uint8_t*>(&packet), sizeof(packet));
  liveChar->notify();
}

class ControlCallbacks final : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* characteristic) override {
    const std::string value = characteristic->getValue();
    if (value.empty()) return;
    switch (static_cast<uint8_t>(value[0])) {
      case 0x01: // Request one current snapshot.
        notifyLive(makePacket());
        break;
      case 0x02: // Request history; client must subscribe first.
        if (historyChar) {
          for (size_t i = 0; i < historyCount; ++i) {
            const size_t index = (historyWriteIndex + HISTORY_CAPACITY - historyCount + i) % HISTORY_CAPACITY;
            historyChar->setValue(reinterpret_cast<const uint8_t*>(&history[index]), sizeof(WearablePacketV1));
            historyChar->notify();
            delay(40);
          }
        }
        break;
      case 0x03: { // Ping.
        const uint8_t pong[] = {'P', 'O', 'N', 'G'};
        if (liveChar) {
          liveChar->setValue(pong, sizeof(pong));
          liveChar->notify();
        }
        break;
      }
      default:
        Serial.printf("Unknown BLE command: 0x%02X\n", static_cast<uint8_t>(value[0]));
        break;
    }
  }
};

class ServerCallbacks final : public NimBLEServerCallbacks {
  void onDisconnect(NimBLEServer* server) override {
    (void)server;
    Serial.println("BLE client disconnected; restarting advertising.");
    NimBLEDevice::startAdvertising();
  }
};

void beginBle() {
  NimBLEDevice::init(BLE_NAME);
  NimBLEDevice::setPower(ESP_PWR_LVL_P9);
  NimBLEServer* server = NimBLEDevice::createServer();
  server->setCallbacks(new ServerCallbacks());
  NimBLEService* service = server->createService(UUID_SERVICE);

  liveChar = service->createCharacteristic(UUID_LIVE, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  NimBLECharacteristic* control = service->createCharacteristic(UUID_CONTROL,
      NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR);
  historyChar = service->createCharacteristic(UUID_HISTORY, NIMBLE_PROPERTY::NOTIFY);
  batteryChar = service->createCharacteristic(UUID_BATTERY,
      NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  NimBLECharacteristic* info = service->createCharacteristic(UUID_INFO, NIMBLE_PROPERTY::READ);
  sosChar = service->createCharacteristic(UUID_SOS, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);

  control->setCallbacks(new ControlCallbacks());
  const char deviceInfo[] = "SALOMAT;fw=0.3.0;protocol=1;board=ESP32;profile=demo";
  info->setValue(deviceInfo);
  const uint8_t battery = 100;
  batteryChar->setValue(&battery, sizeof(battery));
  const uint8_t sosIdle = 0;
  sosChar->setValue(&sosIdle, sizeof(sosIdle));
  const WearablePacketV1 initial = makePacket();
  liveChar->setValue(reinterpret_cast<const uint8_t*>(&initial), sizeof(initial));

  service->start();
  NimBLEAdvertising* advertising = NimBLEDevice::getAdvertising();
  advertising->addServiceUUID(UUID_SERVICE);
  advertising->setScanResponse(true);
  advertising->start();
  Serial.printf("BLE advertising: %s\nService UUID: %s\n", BLE_NAME, UUID_SERVICE);
}

void publishBleSample() {
  if (millis() - lastBleAt < BLE_SAMPLE_INTERVAL_MS) return;
  lastBleAt = millis();
  const WearablePacketV1 packet = makePacket();
  saveHistory(packet);
  notifyLive(packet);
}

bool hasApiCredentials() {
  return strlen(SALOMAT_ACCESS_TOKEN) > 0 && strlen(SALOMAT_FAMILY_MEMBER_ID) > 0;
}

void connectWifi() {
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD, 6);
  Serial.print("Connecting to Wokwi-GUEST");
  const uint32_t started = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - started < 12000) {
    delay(250);
    Serial.print('.');
  }
  if (WiFi.status() == WL_CONNECTED) {
    Serial.printf("\nWi-Fi connected: %s\n", WiFi.localIP().toString().c_str());
  } else {
    Serial.println("\nWi-Fi unavailable; BLE and local simulation continue.");
  }
}

void beginSensors() {
  Wire.begin(PIN_I2C_SDA, PIN_I2C_SCL);
  ppgReady = ppg.begin(Wire, I2C_SPEED_STANDARD);
  if (ppgReady) {
    ppg.setup(60, 4, 2, 100, 411, 4096);
    ppg.setPulseAmplitudeRed(0x0A);
    ppg.setPulseAmplitudeIR(0x1F);
    Serial.println("MAX30102 detected.");
  } else {
    Serial.println("MAX30102 unavailable; GPIO34 potentiometer supplies DEMO BPM only.");
  }

  imuReady = imu.begin(0x68, &Wire);
  if (imuReady) {
    imu.setAccelerometerRange(MPU6050_RANGE_4_G);
    imu.setGyroRange(MPU6050_RANGE_500_DEG);
    imu.setFilterBandwidth(MPU6050_BAND_21_HZ);
    Serial.println("MPU6050 detected.");
  } else {
    Serial.println("MPU6050 unavailable; use the Step test button.");
  }
}

void updateHeartRate() {
  const uint32_t now = millis();
  if (ppgReady) {
    const long ir = ppg.getIR();
    if (checkForBeat(ir)) {
      if (lastBeatAt != 0 && now > lastBeatAt) {
        const float bpm = 60000.0f / static_cast<float>(now - lastBeatAt);
        if (bpm >= 35.0f && bpm <= 200.0f) {
          heartRateBpm = static_cast<int>(bpm + 0.5f);
          syntheticPulse = false;
        }
      }
      lastBeatAt = now;
    }
  }
  if (syntheticPulse || now - lastBeatAt > 4000) {
    const int knob = analogRead(PIN_PULSE_POT);
    heartRateBpm = 45 + (knob * 105) / 4095;
    syntheticPulse = true;
  }
}

void addStep(bool fromButton = false) {
  ++stepsToday;
  Serial.printf("Steps: %lu\n", static_cast<unsigned long>(stepsToday));
  if (fromButton) postMeasurement("STEP_COUNT", stepsToday);
}

void updateMotionAndSteps() {
  const bool buttonPressed = digitalRead(PIN_STEP_BUTTON) == LOW;
  if (buttonPressed && !stepButtonPrevious) addStep(true);
  stepButtonPrevious = buttonPressed;
  if (!imuReady) return;

  sensors_event_t acceleration, gyro, temperature;
  imu.getEvent(&acceleration, &gyro, &temperature);
  accelXmg = static_cast<int16_t>(constrain(acceleration.acceleration.x * 101.97f, -32768.0f, 32767.0f));
  accelYmg = static_cast<int16_t>(constrain(acceleration.acceleration.y * 101.97f, -32768.0f, 32767.0f));
  accelZmg = static_cast<int16_t>(constrain(acceleration.acceleration.z * 101.97f, -32768.0f, 32767.0f));

  const float magnitude = sqrtf(acceleration.acceleration.x * acceleration.acceleration.x +
      acceleration.acceleration.y * acceleration.acceleration.y +
      acceleration.acceleration.z * acceleration.acceleration.z);
  const float delta = fabsf(magnitude - previousMagnitude);
  const uint32_t now = millis();
  if (stepArmed && delta > STEP_DELTA_THRESHOLD && now - lastStepAt >= STEP_DEBOUNCE_MS) {
    addStep();
    lastStepAt = now;
    stepArmed = false;
  } else if (delta < STEP_REARM_THRESHOLD) {
    stepArmed = true;
  }
  previousMagnitude = magnitude;
}

String measurementsUrl() {
  return String(SALOMAT_API_BASE) + "/family/" + SALOMAT_FAMILY_MEMBER_ID + "/measurements";
}

void postMeasurement(const char* type, double value) {
  if (!hasApiCredentials() || WiFi.status() != WL_CONNECTED) return;
  WiFiClient client;
  HTTPClient http;
  if (!http.begin(client, measurementsUrl())) return;
  http.addHeader("Content-Type", "application/json");
  http.addHeader("Authorization", String("Bearer ") + SALOMAT_ACCESS_TOKEN);
  const String body = String("{\"type\":\"") + type + "\",\"value\":" + String(value, 2) +
      ",\"source\":\"WOKWI_SIMULATION\"}";
  const int status = http.POST(body);
  Serial.printf("API %s: HTTP %d\n", type, status);
  http.end();
}

void triggerSos() {
  sosTriggered = true;
  digitalWrite(PIN_SOS_LED, HIGH);
  tone(PIN_BUZZER, 1800, 900);
  const uint8_t event = 1;
  if (sosChar) {
    sosChar->setValue(&event, sizeof(event));
    sosChar->notify();
  }
  Serial.println("SOS DEMO TRIGGERED (not an emergency dispatch service).");
  if (hasApiCredentials()) {
    postMeasurement("HEART_RATE", heartRateBpm);
    postMeasurement("STEP_COUNT", stepsToday);
  }
}

void updateSosButton() {
  const bool pressed = digitalRead(PIN_SOS_BUTTON) == LOW;
  if (!pressed) {
    sosTiming = false;
    if (sosTriggered) {
      const uint8_t idle = 0;
      if (sosChar) {
        sosChar->setValue(&idle, sizeof(idle));
        sosChar->notify();
      }
    }
    sosTriggered = false;
    digitalWrite(PIN_SOS_LED, LOW);
    return;
  }
  if (!sosTiming) {
    sosTiming = true;
    sosPressedAt = millis();
  } else if (!sosTriggered && millis() - sosPressedAt >= SOS_HOLD_MS) {
    triggerSos();
  }
}

void printSample() {
  Serial.printf("{\"kind\":\"wearable_sample\",\"heartRateBpm\":%d,\"stepsToday\":%lu,\"heartRateSource\":\"%s\",\"ppgDetected\":%s,\"imuDetected\":%s,\"demoOnly\":true}\n",
      heartRateBpm, static_cast<unsigned long>(stepsToday), syntheticPulse ? "simulated" : "max30102",
      ppgReady ? "true" : "false", imuReady ? "true" : "false");
}

void uploadIfDue() {
  if (millis() - lastUploadAt < API_UPLOAD_INTERVAL_MS) return;
  lastUploadAt = millis();
  if (!hasApiCredentials()) return;
  postMeasurement("HEART_RATE", heartRateBpm);
  postMeasurement("STEP_COUNT", stepsToday);
}
} // namespace

void setup() {
  Serial.begin(115200);
  pinMode(PIN_SOS_BUTTON, INPUT_PULLUP);
  pinMode(PIN_STEP_BUTTON, INPUT_PULLUP);
  pinMode(PIN_SOS_LED, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  pinMode(PIN_PULSE_POT, INPUT);
  analogReadResolution(12);
  digitalWrite(PIN_SOS_LED, LOW);

  Serial.println("\nSALOMAT wearable prototype - DEMO ONLY");
  beginSensors();
  beginBle();
  connectWifi();
  if (!hasApiCredentials()) Serial.println("API upload disabled: configure include/secrets.h for local testing.");
}

void loop() {
  updateHeartRate();
  updateMotionAndSteps();
  updateSosButton();
  publishBleSample();
  if (millis() - lastSerialAt >= SERIAL_SAMPLE_INTERVAL_MS) {
    lastSerialAt = millis();
    printSample();
  }
  uploadIfDue();
  delay(20);
}
