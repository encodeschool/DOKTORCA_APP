#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <HTTPClient.h>
#include <MAX30105.h>
#include <NimBLEDevice.h>
#include <WiFi.h>
#include <Wire.h>
#include <heartRate.h>
#include <spo2_algorithm.h>
#include <math.h>
#include <string.h>

#if __has_include("secrets.h")
#include "secrets.h"
#else
#include "secrets.example.h"
#endif

namespace {
constexpr uint8_t PIN_I2C_SDA = 21;
constexpr uint8_t PIN_I2C_SCL = 22;
constexpr uint8_t PIN_SOS_BUTTON = 13;
constexpr uint8_t PIN_STEP_BUTTON = 14;
constexpr uint8_t PIN_ECG_POT = 35;
constexpr uint8_t PIN_XRAY_BUTTON = 32;
constexpr uint8_t PIN_XRAY_POT = 33;
constexpr uint8_t PIN_SOS_LED = 2;
constexpr uint8_t PIN_BUZZER = 27;

constexpr uint32_t SOS_HOLD_MS = 3000;
constexpr uint32_t SOS_TEST_DURATION_MS = 5000;
constexpr uint32_t XRAY_SCAN_MS = 3000;
constexpr uint32_t BLE_SAMPLE_INTERVAL_MS = 2000;
constexpr uint32_t SERIAL_SAMPLE_INTERVAL_MS = 2000;
constexpr uint32_t API_UPLOAD_INTERVAL_MS = 60000;
constexpr uint32_t HEART_RATE_TIMEOUT_MS = 4000;
constexpr uint32_t STEP_DEBOUNCE_MS = 280;
constexpr size_t HISTORY_CAPACITY = 60;
constexpr size_t HEART_RATE_AVERAGE_COUNT = 4;
constexpr float STEP_DELTA_THRESHOLD = 1.8f;
constexpr float STEP_REARM_THRESHOLD = 0.7f;
constexpr uint32_t MIN_FINGER_IR = 50000;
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
constexpr char UUID_XRAY[] = "7b7e0008-8f4a-4c2b-9d31-6a5e7f100001";

MAX30105 ppg;
Adafruit_MPU6050 imu;
bool ppgReady = false;
bool imuReady = false;
bool sosTiming = false;
bool sosTriggered = false;
bool sosTestActive = false;
bool stepButtonPrevious = false;
bool xrayButtonPrevious = false;
bool stepArmed = true;
uint32_t sosPressedAt = 0;
uint32_t sosTestStartedAt = 0;
uint32_t lastBeatAt = 0;
uint16_t beatIntervals[HEART_RATE_AVERAGE_COUNT] = {};
size_t beatIntervalIndex = 0;
size_t beatIntervalCount = 0;
uint32_t lastStepAt = 0;
uint32_t lastBleAt = 0;
uint32_t lastSerialAt = 0;
uint32_t lastUploadAt = 0;
uint32_t lastTemperatureAt = 0;
uint32_t xrayStartedAt = 0;
uint32_t stepsToday = 0;
float previousMagnitude = 9.81f;
int heartRateBpm = 0;
int spo2Percent = 0;
int temperatureCtenths = 365;
int16_t ecgMillivolts = 0;
uint8_t xrayStatus = 0;
uint8_t xrayQuality = 0;
uint16_t sequenceNumber = 0;
int16_t accelXmg = 0, accelYmg = 0, accelZmg = 1000;

uint32_t irBuffer[100] = {};
uint32_t redBuffer[100] = {};
size_t opticalBufferIndex = 0;

#pragma pack(push, 1)
struct WearablePacketV2 {
  uint8_t version;
  uint16_t sequence;
  uint32_t uptimeMs;
  uint8_t heartRateBpm;
  uint8_t spo2Percent;
  int16_t temperatureCtenths;
  uint32_t stepsToday;
  int16_t accelXmg;
  int16_t accelYmg;
  int16_t accelZmg;
  uint8_t batteryPercent;
  int16_t ecgMillivolts;
  uint8_t xrayStatus;
  uint8_t xrayQuality;
  uint8_t flags;
  uint8_t reserved[5];
};
#pragma pack(pop)
static_assert(sizeof(WearablePacketV2) == 32, "Protocol v2 must be 32 bytes");

WearablePacketV2 history[HISTORY_CAPACITY] = {};
size_t historyWriteIndex = 0;
size_t historyCount = 0;
NimBLECharacteristic* liveChar = nullptr;
NimBLECharacteristic* historyChar = nullptr;
NimBLECharacteristic* batteryChar = nullptr;
NimBLECharacteristic* sosChar = nullptr;
NimBLECharacteristic* xrayChar = nullptr;

void postMeasurement(const char* type, double value);

WearablePacketV2 makePacket() {
  WearablePacketV2 packet{};
  packet.version = 2;
  packet.sequence = ++sequenceNumber;
  packet.uptimeMs = millis();
  packet.heartRateBpm = static_cast<uint8_t>(constrain(heartRateBpm, 0, 255));
  packet.spo2Percent = static_cast<uint8_t>(constrain(spo2Percent, 0, 100));
  packet.temperatureCtenths = temperatureCtenths;
  packet.stepsToday = stepsToday;
  packet.accelXmg = accelXmg;
  packet.accelYmg = accelYmg;
  packet.accelZmg = accelZmg;
  packet.batteryPercent = 100;
  packet.ecgMillivolts = ecgMillivolts;
  packet.xrayStatus = xrayStatus;
  packet.xrayQuality = xrayQuality;
  packet.flags = (ppgReady ? 0x01 : 0) | (imuReady ? 0x02 : 0) |
                 0x08 | 0x10;
  return packet;
}

void saveHistory(const WearablePacketV2& packet) {
  history[historyWriteIndex] = packet;
  historyWriteIndex = (historyWriteIndex + 1) % HISTORY_CAPACITY;
  if (historyCount < HISTORY_CAPACITY) ++historyCount;
}

void notifyLive(const WearablePacketV2& packet) {
  if (!liveChar) return;
  liveChar->setValue(reinterpret_cast<const uint8_t*>(&packet), sizeof(packet));
  liveChar->notify();
}

void notifyXray() {
  if (!xrayChar) return;
  const uint8_t status[] = {xrayStatus, xrayQuality, 0, 1};
  xrayChar->setValue(status, sizeof(status));
  xrayChar->notify();
}

void startXrayDemoScan() {
  xrayStatus = 1;
  xrayQuality = 0;
  xrayStartedAt = millis();
  notifyXray();
  Serial.println("Virtual X-ray demo scan started (not diagnostic imaging).");
}

void completeXrayDemoScan() {
  const int pot = analogRead(PIN_XRAY_POT);
  xrayStatus = 2;
  xrayQuality = static_cast<uint8_t>(constrain(40 + pot * 60 / 4095, 40, 100));
  notifyXray();
  Serial.printf("Virtual X-ray demo scan complete: quality=%u%%\n", xrayQuality);
}

void startSosTest() {
  sosTestActive = true;
  sosTestStartedAt = millis();
  digitalWrite(PIN_SOS_LED, HIGH);
  tone(PIN_BUZZER, 1800, 900);
  const uint8_t event[] = {1, 1};
  if (sosChar) {
    sosChar->setValue(event, sizeof(event));
    sosChar->notify();
  }
  Serial.println("BLE SOS TEST event sent (not an emergency dispatch).");
}

class ControlCallbacks final : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* characteristic) override {
    const std::string value = characteristic->getValue();
    if (value.empty()) return;
    switch (static_cast<uint8_t>(value[0])) {
      case 0x01:
        notifyLive(makePacket());
        break;
      case 0x02:
        if (historyChar) {
          for (size_t i = 0; i < historyCount; ++i) {
            const size_t index =
                (historyWriteIndex + HISTORY_CAPACITY - historyCount + i) %
                HISTORY_CAPACITY;
            historyChar->setValue(
                reinterpret_cast<const uint8_t*>(&history[index]),
                sizeof(WearablePacketV2));
            historyChar->notify();
            delay(40);
          }
        }
        break;
      case 0x03: {
        const uint8_t pong[] = {'P', 'O', 'N', 'G'};
        if (liveChar) {
          liveChar->setValue(pong, sizeof(pong));
          liveChar->notify();
        }
        break;
      }
      case 0x04:
        startXrayDemoScan();
        break;
      case 0x05:
        stepsToday = 0;
        break;
      case 0x06:
        startSosTest();
        break;
      default:
        Serial.printf("Unknown BLE command: 0x%02X\n",
                      static_cast<uint8_t>(value[0]));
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

  liveChar = service->createCharacteristic(
      UUID_LIVE, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  NimBLECharacteristic* control = service->createCharacteristic(
      UUID_CONTROL, NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR);
  historyChar = service->createCharacteristic(
      UUID_HISTORY, NIMBLE_PROPERTY::NOTIFY);
  batteryChar = service->createCharacteristic(
      UUID_BATTERY, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  NimBLECharacteristic* info = service->createCharacteristic(
      UUID_INFO, NIMBLE_PROPERTY::READ);
  sosChar = service->createCharacteristic(
      UUID_SOS, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  xrayChar = service->createCharacteristic(
      UUID_XRAY, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);

  control->setCallbacks(new ControlCallbacks());
  info->setValue(
      "SALOMAT;fw=2.0.0;protocol=2;board=ESP32;features=HR,SpO2,temp,"
      "steps,ECG,xray-demo");
  const uint8_t battery = 100;
  batteryChar->setValue(&battery, sizeof(battery));
  const uint8_t sosIdle = 0;
  sosChar->setValue(&sosIdle, sizeof(sosIdle));
  const uint8_t xrayIdle[] = {0, 0, 0, 1};
  xrayChar->setValue(xrayIdle, sizeof(xrayIdle));
  const WearablePacketV2 initial = makePacket();
  liveChar->setValue(
      reinterpret_cast<const uint8_t*>(&initial), sizeof(initial));

  service->start();
  NimBLEAdvertising* advertising = NimBLEDevice::getAdvertising();
  advertising->addServiceUUID(UUID_SERVICE);
  advertising->setScanResponse(true);
  advertising->start();
  Serial.printf("BLE advertising: %s\nService UUID: %s\n", BLE_NAME,
                UUID_SERVICE);
}

void publishBleSample() {
  if (millis() - lastBleAt < BLE_SAMPLE_INTERVAL_MS) return;
  lastBleAt = millis();
  const WearablePacketV2 packet = makePacket();
  saveHistory(packet);
  notifyLive(packet);
}

bool hasApiCredentials() {
  return strlen(SALOMAT_ACCESS_TOKEN) > 0 &&
         strlen(SALOMAT_FAMILY_MEMBER_ID) > 0;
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
    Serial.printf("\nWi-Fi connected: %s\n",
                  WiFi.localIP().toString().c_str());
  } else {
    Serial.println("\nWi-Fi unavailable; BLE and local simulation continue.");
  }
}

void beginSensors() {
  Wire.begin(PIN_I2C_SDA, PIN_I2C_SCL);
  ppgReady = ppg.begin(Wire, I2C_SPEED_STANDARD);
  if (ppgReady) {
    ppg.setup(60, 1, 2, 100, 411, 4096);
    ppg.setPulseAmplitudeRed(0x0A);
    ppg.setPulseAmplitudeIR(0x1F);
    Serial.println("MAX30102 detected.");
  } else {
    Serial.println("MAX30102 unavailable; heart rate will remain unavailable.");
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

void updateOpticalSensors() {
  if (!ppgReady) {
    heartRateBpm = 0;
    spo2Percent = 0;
    lastBeatAt = 0;
    beatIntervalCount = 0;
    beatIntervalIndex = 0;
    return;
  }
  ppg.check();
  const uint32_t now = millis();
  if (lastBeatAt != 0 && now - lastBeatAt > HEART_RATE_TIMEOUT_MS) {
    heartRateBpm = 0;
    spo2Percent = 0;
    lastBeatAt = 0;
    beatIntervalCount = 0;
    beatIntervalIndex = 0;
  }
  if (!ppg.available()) return;

  const uint32_t ir = ppg.getIR();
  const uint32_t red = ppg.getRed();
  if (ir < MIN_FINGER_IR) {
    if (opticalBufferIndex != 0) {
      memset(irBuffer, 0, sizeof(irBuffer));
      memset(redBuffer, 0, sizeof(redBuffer));
      opticalBufferIndex = 0;
    }
    heartRateBpm = 0;
    spo2Percent = 0;
    lastBeatAt = 0;
    beatIntervalCount = 0;
    beatIntervalIndex = 0;
    ppg.nextSample();
    return;
  }

  irBuffer[opticalBufferIndex] = ir;
  redBuffer[opticalBufferIndex] = red;
  opticalBufferIndex = (opticalBufferIndex + 1) % 100;
  ppg.nextSample();

  if (checkForBeat(ir)) {
    if (lastBeatAt != 0 && now > lastBeatAt) {
      const uint32_t interval = now - lastBeatAt;
      if (interval >= 300 && interval <= 1714) {
        beatIntervals[beatIntervalIndex] = static_cast<uint16_t>(interval);
        beatIntervalIndex = (beatIntervalIndex + 1) % HEART_RATE_AVERAGE_COUNT;
        if (beatIntervalCount < HEART_RATE_AVERAGE_COUNT) {
          ++beatIntervalCount;
        }

        uint32_t intervalTotal = 0;
        for (size_t i = 0; i < beatIntervalCount; ++i) {
          intervalTotal += beatIntervals[i];
        }
        const uint32_t averageInterval = intervalTotal / beatIntervalCount;
        heartRateBpm = static_cast<int>((60000 + averageInterval / 2) /
                                        averageInterval);
      } else {
        heartRateBpm = 0;
        beatIntervalCount = 0;
        beatIntervalIndex = 0;
      }
    }
    lastBeatAt = now;
  }

  if (opticalBufferIndex == 0) {
    int32_t calculatedSpo2 = 0;
    int32_t calculatedHeartRate = 0;
    int8_t validSpo2 = 0;
    int8_t validHeartRate = 0;
    maxim_heart_rate_and_oxygen_saturation(
        irBuffer, 100, redBuffer, &calculatedSpo2, &validSpo2,
        &calculatedHeartRate, &validHeartRate);
    if (validSpo2 && calculatedSpo2 >= 70 && calculatedSpo2 <= 100) {
      spo2Percent = calculatedSpo2;
    } else {
      spo2Percent = 0;
    }
    if (validHeartRate && calculatedHeartRate >= 35 &&
        calculatedHeartRate <= 200) {
      heartRateBpm = calculatedHeartRate;
    }
  }
}

void updateTemperature() {
  const uint32_t now = millis();
  if (ppgReady && now - lastTemperatureAt >= 1000) {
    lastTemperatureAt = now;
    temperatureCtenths =
        static_cast<int16_t>(constrain(ppg.readTemperature() * 10, -32768, 32767));
  }
}

void updateEcgDemo() {
  const int knob = analogRead(PIN_ECG_POT);
  const float phase = static_cast<float>(millis() % 1000) / 1000.0f;
  const float waveform = sinf(phase * 2.0f * PI) * 250.0f;
  const float offset = (knob - 2048) * 0.8f;
  ecgMillivolts =
      static_cast<int16_t>(constrain(waveform + offset, -2500, 2500));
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
  accelXmg = static_cast<int16_t>(constrain(
      acceleration.acceleration.x * 101.97f, -32768.0f, 32767.0f));
  accelYmg = static_cast<int16_t>(constrain(
      acceleration.acceleration.y * 101.97f, -32768.0f, 32767.0f));
  accelZmg = static_cast<int16_t>(constrain(
      acceleration.acceleration.z * 101.97f, -32768.0f, 32767.0f));

  const float magnitude =
      sqrtf(acceleration.acceleration.x * acceleration.acceleration.x +
            acceleration.acceleration.y * acceleration.acceleration.y +
            acceleration.acceleration.z * acceleration.acceleration.z);
  const float delta = fabsf(magnitude - previousMagnitude);
  const uint32_t now = millis();
  if (stepArmed && delta > STEP_DELTA_THRESHOLD &&
      now - lastStepAt >= STEP_DEBOUNCE_MS) {
    addStep();
    lastStepAt = now;
    stepArmed = false;
  } else if (delta < STEP_REARM_THRESHOLD) {
    stepArmed = true;
  }
  previousMagnitude = magnitude;
}

void updateXrayDemo() {
  const bool buttonPressed = digitalRead(PIN_XRAY_BUTTON) == LOW;
  if (buttonPressed && !xrayButtonPrevious) startXrayDemoScan();
  xrayButtonPrevious = buttonPressed;
  if (xrayStatus == 1 && millis() - xrayStartedAt >= XRAY_SCAN_MS) {
    completeXrayDemoScan();
  }
}

String measurementsUrl() {
  return String(SALOMAT_API_BASE) + "/family/" + SALOMAT_FAMILY_MEMBER_ID +
         "/measurements";
}

void postMeasurement(const char* type, double value) {
  if (!hasApiCredentials() || WiFi.status() != WL_CONNECTED) return;
  WiFiClient client;
  HTTPClient http;
  if (!http.begin(client, measurementsUrl())) return;
  http.addHeader("Content-Type", "application/json");
  http.addHeader("Authorization", String("Bearer ") + SALOMAT_ACCESS_TOKEN);
  const String body = String("{\"type\":\"") + type +
                      "\",\"value\":" + String(value, 2) +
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
    if (heartRateBpm > 0) postMeasurement("HEART_RATE", heartRateBpm);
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
    if (!sosTestActive) digitalWrite(PIN_SOS_LED, LOW);
    return;
  }
  if (!sosTiming) {
    sosTiming = true;
    sosPressedAt = millis();
  } else if (!sosTriggered && millis() - sosPressedAt >= SOS_HOLD_MS) {
    triggerSos();
  }
}

void updateSosTest() {
  if (!sosTestActive || millis() - sosTestStartedAt < SOS_TEST_DURATION_MS) {
    return;
  }
  sosTestActive = false;
  const uint8_t event[] = {0, 1};
  if (sosChar) {
    sosChar->setValue(event, sizeof(event));
    sosChar->notify();
  }
  if (!sosTriggered) digitalWrite(PIN_SOS_LED, LOW);
}

void printSample() {
  Serial.printf(
      "{\"kind\":\"wearable_sample\",\"heartRateBpm\":%d,"
      "\"spo2Percent\":%d,\"temperatureC\":%.1f,\"stepsToday\":%lu,"
      "\"ecgMillivolts\":%d,\"xrayStatus\":%u,\"xrayQuality\":%u,"
      "\"ppgDetected\":%s,\"heartRateValid\":%s,"
      "\"imuDetected\":%s,\"demoOnly\":true}\n",
      heartRateBpm, spo2Percent, temperatureCtenths / 10.0f,
      static_cast<unsigned long>(stepsToday), ecgMillivolts, xrayStatus,
      xrayQuality, ppgReady ? "true" : "false",
      heartRateBpm > 0 ? "true" : "false", imuReady ? "true" : "false");
}

void uploadIfDue() {
  if (millis() - lastUploadAt < API_UPLOAD_INTERVAL_MS) return;
  lastUploadAt = millis();
  if (!hasApiCredentials()) return;
  if (heartRateBpm > 0) postMeasurement("HEART_RATE", heartRateBpm);
  if (spo2Percent > 0) {
    postMeasurement("OXYGEN_SATURATION", spo2Percent);
  }
  postMeasurement("TEMPERATURE", temperatureCtenths / 10.0);
  postMeasurement("STEP_COUNT", stepsToday);
}
} // namespace

void setup() {
  Serial.begin(115200);
  pinMode(PIN_SOS_BUTTON, INPUT_PULLUP);
  pinMode(PIN_STEP_BUTTON, INPUT_PULLUP);
  pinMode(PIN_XRAY_BUTTON, INPUT_PULLUP);
  pinMode(PIN_SOS_LED, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  pinMode(PIN_ECG_POT, INPUT);
  pinMode(PIN_XRAY_POT, INPUT);
  analogReadResolution(12);
  digitalWrite(PIN_SOS_LED, LOW);

  Serial.println("\nSALOMAT wearable prototype - DEMO ONLY");
  beginSensors();
  beginBle();
  connectWifi();
  if (!hasApiCredentials()) {
    Serial.println("API upload disabled: configure include/secrets.h.");
  }
}

void loop() {
  updateOpticalSensors();
  updateTemperature();
  updateEcgDemo();
  updateMotionAndSteps();
  updateSosButton();
  updateSosTest();
  updateXrayDemo();
  publishBleSample();
  if (millis() - lastSerialAt >= SERIAL_SAMPLE_INTERVAL_MS) {
    lastSerialAt = millis();
    printSample();
  }
  uploadIfDue();
  delay(20);
}
