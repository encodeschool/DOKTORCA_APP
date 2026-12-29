# SALOMAT wearable band — Wokwi + ESP32 + BLE + Flutter sample

This project implements a development prototype for an ESP32 DevKit C v4.
It reads MAX30102 heart-rate/SpO2/temperature data, reads MPU6050 motion,
counts movement-based steps, exposes a virtual ECG/EKG demo input, and
provides a virtual X-ray demo status flow. The ESP32 is the BLE peripheral /
GATT server; the phone is the central / GATT client. The SOS button held for
3 seconds activates the LED, buzzer and BLE SOS notification.

> **Prototype only:** this is not a medical device or emergency system. Pulse and SpO2 are estimates from the MAX30102 and are not clinically validated. When no usable pulse signal is detected, the device reports no reading; it does not generate a fallback BPM. The fixed 100% battery is simulated. Do not rely on SOS for emergency response.

## Wiring / Wokwi

The `diagram.json` in this archive is the wiring layout supplied in the conversation. Pin map:

- GPIO21 SDA and GPIO22 SCL: both MAX30102 and MPU6050 (shared I2C bus).
- 3V3 and GND: both sensors.
- GPIO13: red SOS pushbutton to GND; hold 3 seconds.
- GPIO14: green step-test pushbutton to GND.
- GPIO35: virtual ECG/EKG waveform potentiometer.
- GPIO32: virtual X-ray demo button.
- GPIO33: virtual X-ray quality potentiometer.
- GPIO2: 220-ohm resistor then LED anode; LED cathode to GND.
- GPIO27: buzzer positive; buzzer negative to GND.

## Build and run

1. Install VS Code, PlatformIO IDE, and the Wokwi extension.
2. Open this folder (the folder containing `platformio.ini`).
3. Build: `pio run`.
4. Start Wokwi from `diagram.json`; open Serial Monitor at 115200 baud.
5. For a physical board, flash with `pio run -t upload`.
6. Place a finger gently over the MAX30102 sensor during bench tests. Keep it
   still while the sensor detects a pulse. Use a BLE scanner or your Flutter
   app to find `SALOMAT-BAND`.

### LED connection test

The standalone test prints `Hello, ESP32!` to the Serial Monitor and blinks
GPIO2 every 500 ms. Connect GPIO2 through a 220-ohm resistor to the LED anode
(long leg), and connect the LED cathode (short leg) to GND. Build and upload
this test instead of the wearable firmware:

```bash
pio run -e esp32dev-led-test
pio run -e esp32dev-led-test -t upload
```

Open the Serial Monitor at 115200 baud. The normal `esp32dev` environment
continues to build the wearable firmware.

PlatformIO dependencies are declared in `platformio.ini`: NimBLE-Arduino, SparkFun MAX3010x, Adafruit MPU6050, and Adafruit Unified Sensor. Firmware builds were verified; hardware behavior still needs to be checked on the physical board.

## BLE profile

The ESP32 is the BLE peripheral / GATT server; the phone is the central /
GATT client. UUIDs and packet layout are in `mobile/flutter/lib/salomat_ble_protocol.dart`
and `docs/BLE_INTEGRATION.md`. Live protocol-v2 samples notify every 2 seconds.
History is a 60-packet volatile RAM ring buffer. Control commands:
`0x01` snapshot, `0x02` history, `0x03` ping, `0x04` virtual X-ray demo,
`0x05` reset steps. SOS characteristic notifies `1` after the 3-second hold
and `0` after release.

## Flutter integration

In your existing Flutter app:

```bash
flutter pub add flutter_blue_plus
```

Copy `mobile/flutter/lib/salomat_ble_protocol.dart` and `salomat_ble_service.dart` into your app's `lib/` folder. Example:

```dart
final band = SalomatBleService();
final results = await band.scan();
if (results.isNotEmpty) {
  await band.connect(results.first.device);
  final subscription = band.measurements.listen((packet) {
    // Persist packet locally (SQLite/Drift) before backend sync.
    print('HR: ${packet.heartRateBpm}; steps: ${packet.stepsToday}');
  });
  final sosSubscription = band.sosEvents.listen((active) {
    if (active) print('SOS button activated on band');
  });
  await band.requestSnapshot();
  await band.requestHistory();
  // Cancel subscriptions and call await band.dispose() when finished.
}
```

Configure Android Bluetooth permissions and iOS Bluetooth usage descriptions according to the installed `flutter_blue_plus` version. Android 12+ needs `BLUETOOTH_SCAN` and `BLUETOOTH_CONNECT` runtime permissions.

## Optional backend upload

Copy `include/secrets.example.h` to `include/secrets.h`, then fill in a development API base URL, access token, and family-member ID. `secrets.h` is git-ignored. Never commit tokens or use production credentials in Wokwi. For simulated ESP32-to-host API calls, use Wokwi's private IoT gateway and the correct host URL. The default demo base is `http://host.wokwi.internal:8080/api/v1`.

## Limitations before production

- BLE pairing/bonding and authenticated device enrollment are not implemented; do not expose personal data over this prototype.
- History is RAM-only and is lost on reset. Add persistent flash/NVS storage and robust sync acknowledgements.
- Battery is hardcoded to 100%; add a fuel gauge and protected LiPo charging circuit.
- No wall-clock sync exists; packet uptime is not UTC time.
- SOS is a local demo alert plus BLE event, not a verified notification/dispatch flow.
- HR/SpO2/temperature/ECG/EKG estimates need sensor validation and signal-quality algorithms.
- The virtual X-ray flow is only a status demo; it does not produce or interpret X-ray images.
- OTA signing, secure boot, flash encryption, privacy controls, and backend idempotency are still required.
