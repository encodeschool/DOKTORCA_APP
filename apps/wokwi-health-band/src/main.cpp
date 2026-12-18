#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <HTTPClient.h>
#include <MAX30105.h>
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
constexpr uint8_t kI2cSdaPin = 21;
constexpr uint8_t kI2cSclPin = 22;
constexpr uint8_t kSosButtonPin = 13;
constexpr uint8_t kStepButtonPin = 14;
constexpr uint8_t kPulseInputPin = 34;
constexpr uint8_t kAlertLedPin = 2;
constexpr uint8_t kBuzzerPin = 27;

constexpr uint32_t kSosHoldMs = 3000;
constexpr uint32_t kSampleLogMs = 2000;
constexpr uint32_t kUploadMs = 60000;
constexpr uint32_t kStepDebounceMs = 280;
constexpr float kStepMovementThreshold = 1.8f;
constexpr float kStepQuietThreshold = 0.7f;

constexpr char kWifiSsid[] = "Wokwi-GUEST";
constexpr char kWifiPassword[] = "";

MAX30105 pulseSensor;
Adafruit_MPU6050 motionSensor;
bool pulseSensorReady = false;
bool motionSensorReady = false;
bool sosTiming = false;
bool sosSent = false;
bool stepButtonWasPressed = false;
bool stepArmed = true;
bool usingSyntheticPulse = true;

uint32_t sosPressedAt = 0;
uint32_t lastBeatAt = 0;
uint32_t lastStepAt = 0;
uint32_t lastSampleLogAt = 0;
uint32_t lastUploadAt = 0;
uint32_t stepsToday = 0;
float previousAcceleration = 9.81f;
int heartRateBpm = 72;

void postMeasurement(const char* type, double value);

bool hasApiCredentials() {
  return strlen(SALOMAT_ACCESS_TOKEN) > 0 &&
         strlen(SALOMAT_FAMILY_MEMBER_ID) > 0;
}

void connectWifi() {
  Serial.print("Connecting to Wokwi-GUEST");
  WiFi.begin(kWifiSsid, kWifiPassword, 6);

  const uint32_t startedAt = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - startedAt < 15000) {
    delay(250);
    Serial.print(".");
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.printf("\nWi-Fi connected: %s\n", WiFi.localIP().toString().c_str());
  } else {
    Serial.println("\nWi-Fi unavailable; local sensor simulation continues.");
  }
}

void beginSensors() {
  Wire.begin(kI2cSdaPin, kI2cSclPin);

  pulseSensorReady = pulseSensor.begin(Wire, I2C_SPEED_STANDARD);
  if (pulseSensorReady) {
    pulseSensor.setup(60, 4, 2, 100, 411, 4096);
    pulseSensor.setPulseAmplitudeRed(0x0A);
    pulseSensor.setPulseAmplitudeIR(0x1F);
    Serial.println("MAX30102 ready.");
  } else {
    Serial.println("MAX30102 not detected; using the BPM simulation knob.");
  }

  motionSensorReady = motionSensor.begin(0x68, &Wire);
  if (motionSensorReady) {
    motionSensor.setAccelerometerRange(MPU6050_RANGE_4_G);
    motionSensor.setGyroRange(MPU6050_RANGE_500_DEG);
    motionSensor.setFilterBandwidth(MPU6050_BAND_21_HZ);
    Serial.println("MPU6050 ready.");
  } else {
    Serial.println("MPU6050 not detected; use the Step test button.");
  }
}

void updateHeartRate() {
  const uint32_t now = millis();
  if (pulseSensorReady) {
    const long infrared = pulseSensor.getIR();
    if (checkForBeat(infrared)) {
      if (lastBeatAt != 0) {
        const float candidate = 60000.0f / (now - lastBeatAt);
        if (candidate >= 35.0f && candidate <= 200.0f) {
          heartRateBpm = static_cast<int>(candidate + 0.5f);
          usingSyntheticPulse = false;
        }
      }
      lastBeatAt = now;
    }
  }

  if (usingSyntheticPulse || now - lastBeatAt > 4000) {
    const int knob = analogRead(kPulseInputPin);
    heartRateBpm = 45 + (knob * 105) / 4095;
    usingSyntheticPulse = true;
  }
}

void addStep(bool uploadImmediately = false) {
  ++stepsToday;
  Serial.printf("Step count: %lu\n", static_cast<unsigned long>(stepsToday));
  if (uploadImmediately) postMeasurement("STEP_COUNT", stepsToday);
}

void updateSteps() {
  const bool stepButtonPressed = digitalRead(kStepButtonPin) == LOW;
  if (stepButtonPressed && !stepButtonWasPressed) {
    addStep(true);
  }
  stepButtonWasPressed = stepButtonPressed;

  if (!motionSensorReady) return;

  sensors_event_t acceleration;
  sensors_event_t gyro;
  sensors_event_t temperature;
  motionSensor.getEvent(&acceleration, &gyro, &temperature);

  const float magnitude = sqrtf(
      acceleration.acceleration.x * acceleration.acceleration.x +
      acceleration.acceleration.y * acceleration.acceleration.y +
      acceleration.acceleration.z * acceleration.acceleration.z);
  const float change = fabsf(magnitude - previousAcceleration);
  const uint32_t now = millis();

  if (stepArmed && change > kStepMovementThreshold &&
      now - lastStepAt >= kStepDebounceMs) {
    addStep();
    lastStepAt = now;
    stepArmed = false;
  } else if (change < kStepQuietThreshold) {
    stepArmed = true;
  }
  previousAcceleration = magnitude;
}

String measurementUrl() {
  return String(SALOMAT_API_BASE) + "/family/" +
         SALOMAT_FAMILY_MEMBER_ID + "/measurements";
}

void postMeasurement(const char* type, double value) {
  if (!hasApiCredentials() || WiFi.status() != WL_CONNECTED) return;

  WiFiClient client;
  HTTPClient http;
  if (!http.begin(client, measurementUrl())) {
    Serial.printf("Could not start upload for %s.\n", type);
    return;
  }

  http.addHeader("Content-Type", "application/json");
  http.addHeader("Authorization", String("Bearer ") + SALOMAT_ACCESS_TOKEN);
  const String body = String("{\"type\":\"") + type +
                      "\",\"value\":" + String(value, 2) +
                      ",\"source\":\"WOKWI_SIMULATION\"}";
  const int status = http.POST(body);
  if (status >= 200 && status < 300) {
    Serial.printf("Uploaded %s measurement.\n", type);
  } else {
    Serial.printf("Upload failed for %s (HTTP %d).\n", type, status);
  }
  http.end();
}

void emitSample() {
  Serial.printf(
      "{\"kind\":\"wearable_sample\",\"heartRateBpm\":%d,"
      "\"stepsToday\":%lu,\"pulseSource\":\"%s\",\"demoOnly\":true}\n",
      heartRateBpm, static_cast<unsigned long>(stepsToday),
      usingSyntheticPulse ? "simulated" : "max30102");
}

void findNearbyDoctor() {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("SOS demo: no network; nearby-doctor lookup skipped.");
    return;
  }

  const bool pulseOutsideDemoRange = heartRateBpm < 50 || heartRateBpm > 120;
  String url = String(SALOMAT_API_BASE) +
               "/doctors/nearby?latitude=" + String(SIMULATED_LATITUDE, 4) +
               "&longitude=" + String(SIMULATED_LONGITUDE, 4) +
               "&radius=10";
  if (pulseOutsideDemoRange) {
    url += "&specialization=Cardiology";
  }

  WiFiClient client;
  HTTPClient http;
  if (!http.begin(client, url)) {
    Serial.println("SOS demo: could not start nearby-doctor lookup.");
    return;
  }

  const int status = http.GET();
  Serial.printf("SOS demo: nearby-doctor lookup returned HTTP %d.\n", status);
  if (status >= 200 && status < 300) {
    Serial.println(http.getString());
  }
  http.end();
}

void triggerSos() {
  sosSent = true;
  digitalWrite(kAlertLedPin, HIGH);
  tone(kBuzzerPin, 1800, 900);
  Serial.println(
      "{\"kind\":\"simulated_sos\",\"holdMs\":3000,\"demoOnly\":true}");

  if (hasApiCredentials()) {
    postMeasurement("HEART_RATE", heartRateBpm);
    postMeasurement("STEP_COUNT", stepsToday);
  } else {
    Serial.println(
        "Health upload disabled. Add a local secrets.h to connect your account.");
  }
  findNearbyDoctor();
}

void updateSosButton() {
  const bool pressed = digitalRead(kSosButtonPin) == LOW;
  if (!pressed) {
    sosTiming = false;
    sosSent = false;
    digitalWrite(kAlertLedPin, LOW);
    return;
  }

  if (!sosTiming) {
    sosTiming = true;
    sosPressedAt = millis();
  } else if (!sosSent && millis() - sosPressedAt >= kSosHoldMs) {
    triggerSos();
  }
}

void uploadMeasurementsIfDue() {
  if (millis() - lastUploadAt < kUploadMs) return;
  lastUploadAt = millis();

  if (!hasApiCredentials()) return;
  postMeasurement("HEART_RATE", heartRateBpm);
  if (stepsToday > 0) {
    postMeasurement("STEP_COUNT", stepsToday);
  }
}
}  // namespace

void setup() {
  Serial.begin(115200);
  pinMode(kSosButtonPin, INPUT_PULLUP);
  pinMode(kStepButtonPin, INPUT_PULLUP);
  pinMode(kAlertLedPin, OUTPUT);
  pinMode(kBuzzerPin, OUTPUT);
  analogReadResolution(12);

  Serial.println("\nSalomat wrist-band simulation. Demo data only.");
  beginSensors();
  connectWifi();
  if (hasApiCredentials()) {
    postMeasurement("STEP_COUNT", stepsToday);
  } else {
    Serial.println("API uploads are off until secrets.h is configured.");
  }
}

void loop() {
  updateHeartRate();
  updateSteps();
  updateSosButton();

  if (millis() - lastSampleLogAt >= kSampleLogMs) {
    lastSampleLogAt = millis();
    emitSample();
  }
  uploadMeasurementsIfDue();
  delay(20);
}
