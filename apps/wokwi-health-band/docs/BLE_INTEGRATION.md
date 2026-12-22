# Salomat BLE integration (protocol v1)

This project now exposes a custom Bluetooth Low Energy GATT service from the
ESP32 firmware. The Flutter snippets in `mobile/flutter/lib/` are a transport
and packet-decoding reference; they are not a complete mobile application and
must be integrated into the existing app's state management, local database,
permissions, and backend sync flow.

## GATT profile

The wristband is the BLE peripheral/GATT server. The phone is the central/GATT
client. The peripheral advertises as `SALOMAT-BAND` and advertises the service
UUID below.

| Attribute | UUID | Properties | Meaning |
|---|---|---|---|
| Salomat Wearable Service | `7b7e0001-8f4a-4c2b-9d31-6a5e7f100001` | Primary service | Custom wearable service |
| Live Measurement | `7b7e0002-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify | Latest 20-byte packet; periodic notifications every 2 seconds |
| Control | `7b7e0003-8f4a-4c2b-9d31-6a5e7f100001` | Write, Write Without Response | One-byte commands |
| History | `7b7e0004-8f4a-4c2b-9d31-6a5e7f100001` | Notify | Historical 20-byte packets after command `0x02` |
| Battery | `7b7e0005-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify | Prototype currently reports a fixed 100% (no fuel gauge is wired) |
| Device Info | `7b7e0006-8f4a-4c2b-9d31-6a5e7f100001` | Read | Firmware and protocol metadata |
| SOS Event | `7b7e0007-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify | `1` while SOS is held after 3 seconds; `0` after release |

### Control commands

| Byte | Name | Result |
|---|---|---|
| `0x01` | Request snapshot | Sends one current packet on Live Measurement |
| `0x02` | Request history | Streams retained packets oldest-to-newest on History |
| `0x03` | Ping | Sends ASCII `PONG` on Live Measurement |

The history is a 60-packet ring buffer in RAM. With the current 2-second sample
period it retains approximately two minutes. It is lost on reset or power loss.
The phone should subscribe to History notifications before writing `0x02`.

## Binary packet v1

All multi-byte integers are little-endian. Every measurement/history notification
is exactly 20 bytes.

| Offset | Size | Type | Field | Unit / meaning |
|---:|---:|---|---|---|
| 0 | 1 | `uint8` | protocolVersion | `1` |
| 1 | 2 | `uint16` | sequence | Incrementing packet sequence (wraps at 65535) |
| 3 | 4 | `uint32` | uptimeMs | Device uptime in milliseconds; not wall-clock time |
| 7 | 1 | `uint8` | heartRateBpm | BPM; simulated when PPG beat detection is unavailable |
| 8 | 4 | `uint32` | stepsToday | Current in-memory step count |
| 12 | 2 | `int16` | accelXmg | Acceleration in milli-g |
| 14 | 2 | `int16` | accelYmg | Acceleration in milli-g |
| 16 | 2 | `int16` | accelZmg | Acceleration in milli-g |
| 18 | 1 | `uint8` | batteryPercent | Fixed 100 in this prototype |
| 19 | 1 | `uint8` | flags | bit 0: MAX3010x detected; bit 1: MPU6050 detected; bit 2: heart rate is synthetic/demo |

Do not infer a valid measurement from a numeric value alone. Check the flags and
maintain data-quality metadata in the app. In particular, the current firmware
falls back to a potentiometer-generated heart rate if no optical beat is found.

## Flutter integration

Add the package to the existing Flutter app:

```bash
flutter pub add flutter_blue_plus
```

Use the supplied files:

- `mobile/flutter/lib/salomat_ble_protocol.dart` — UUIDs, command bytes, and
  strict 20-byte packet decoder.
- `mobile/flutter/lib/salomat_ble_service.dart` — scanning, connecting, GATT
  discovery, notifications, snapshot/history commands, and disconnect cleanup.

Example use:

```dart
final band = SalomatBleService();
final results = await band.scan();
if (results.isNotEmpty) {
  await band.connect(results.first.device);
  final subscription = band.measurements.listen((packet) {
    // Persist packet locally before backend synchronization.
    print('HR=${packet.heartRateBpm}, steps=${packet.stepsToday}');
  });
  await band.requestSnapshot();
  // Later: await subscription.cancel(); await band.dispose();
}
```

Request platform permissions and follow the current `flutter_blue_plus`
platform setup guide for your package version. Android 12+ requires runtime
Nearby Devices permissions (`BLUETOOTH_SCAN` and `BLUETOOTH_CONNECT`); older
Android versions may require location permission for scanning. iOS requires a
Bluetooth usage description in `Info.plist`. Do not request location unless
needed by your product and disclosed to the user.

## Recommended phone-to-backend flow

1. Subscribe to Live Measurement and History.
2. Decode the 20-byte packet and reject unsupported protocol versions or bad
   lengths.
3. Track the sequence number and device identity; detect duplicates and gaps.
4. Attach phone receive time. Device uptime is not a UTC timestamp.
5. Persist the packet to SQLite/Drift first, with a pending-sync state.
6. Upload batches over HTTPS to the authenticated backend when online.
7. Mark records synced only after a successful server acknowledgement. Use
   idempotency keys on the backend to avoid duplicates after retries.

The current firmware's optional Wi-Fi upload is retained for the existing Wokwi
Salomat API demonstration. It is separate from BLE and is not needed for the
phone-mediated architecture above. Do not embed a production user's JWT in
firmware.

## Security and production gaps

**This BLE prototype currently has no authenticated bonding/encryption or
per-device identity provisioning.** It is suitable for development bench tests
only. Before real-user use, add unique device credentials, authenticated BLE
pairing/bonding, encrypted characteristics, secure enrollment/revocation,
replay protection, signed OTA firmware, secure boot/flash protection where
supported, and a threat model. Do not use a shared hard-coded passkey.

Other limitations that remain intentionally visible:

- The ESP32 prototype reports a fixed battery level; add a fuel gauge and
  battery protection/charging design for hardware.
- History is volatile RAM, not persistent flash.
- No real-time clock/time synchronization is implemented.
- The current SOS action is local demo alarm + existing doctor lookup, not a
  verified emergency notification/dispatch workflow.
- The current MAX30102 and MPU6050 algorithms are demonstration-level and not
  validated for medical or wellness claims.
- Wokwi simulation is useful for firmware builds and sensor-flow tests, but a
  physical ESP32 is recommended for testing phone-to-band BLE discovery and
  connection. Simulator BLE radio behavior may not expose a peripheral to a
  physical phone in the same way as a real board.


## Wiring used by `diagram.json`

| ESP32 pin | Component | Purpose |
|---|---|---|
| GPIO21 / GPIO22 | MAX30102 + MPU6050 | Shared I2C SDA / SCL |
| 3V3 / GND | Both sensors | Sensor power and common ground |
| GPIO13 | Red pushbutton | SOS, hold for 3 seconds (active LOW) |
| GPIO14 | Green pushbutton | Add one test step (active LOW) |
| GPIO34 | Potentiometer SIG | Simulated BPM input if optical beat detection is unavailable |
| GPIO2 | LED through 220 ohm resistor | SOS visual alarm |
| GPIO27 | Buzzer | SOS audible demo alarm |

The potentiometer is deliberately a simulation fallback, not a heart-rate sensor.
The 100% battery value is also a placeholder because the diagram has no battery
fuel-gauge circuit.
