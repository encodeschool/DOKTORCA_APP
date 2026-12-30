# Salomat BLE integration (protocol v2)

The ESP32 is the BLE peripheral / GATT server and the phone is the central /
GATT client. The peripheral advertises `SALOMAT-BAND` and the service UUID below.

## GATT profile

| Attribute | UUID | Properties |
|---|---|---|
| Salomat Wearable Service | `7b7e0001-8f4a-4c2b-9d31-6a5e7f100001` | Primary service |
| Live Measurement | `7b7e0002-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify |
| Control | `7b7e0003-8f4a-4c2b-9d31-6a5e7f100001` | Write, Write Without Response |
| History | `7b7e0004-8f4a-4c2b-9d31-6a5e7f100001` | Notify |
| Battery | `7b7e0005-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify |
| Device Info | `7b7e0006-8f4a-4c2b-9d31-6a5e7f100001` | Read |
| SOS Event | `7b7e0007-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify |
| Virtual X-ray status | `7b7e0008-8f4a-4c2b-9d31-6a5e7f100001` | Read, Notify |

## Control commands

| Byte | Result |
|---|---|
| `0x01` | Send one current snapshot on Live |
| `0x02` | Stream the 60-packet history ring buffer |
| `0x03` | Send `PONG` on Live |
| `0x04` | Start the virtual X-ray demo scan |
| `0x05` | Reset the in-memory step counter |
| `0x06` | Trigger a five-second BLE SOS test event (no emergency dispatch) |

The physical SOS button continues to report a one-byte active/inactive value.
The BLE test command reports two bytes: active state (`1` active, `0` inactive)
and a test marker (`1`). The mobile app's confirmed test button sends command
`0x06`, then forwards the test to admin accounts as `SOS_TEST`. A one-byte
physical-button activation is forwarded as an `SOS` alert. Neither event
contacts emergency services.

## Binary packet v2

Every Live or History notification is exactly 32 bytes. Multi-byte integers are
little-endian.

| Offset | Size | Field |
|---:|---:|---|
| 0 | 1 | protocol version (`2`) |
| 1 | 2 | sequence |
| 3 | 4 | uptime milliseconds |
| 7 | 1 | heart rate BPM |
| 8 | 1 | SpO2 percent |
| 9 | 2 | temperature in tenth-degrees Celsius |
| 11 | 4 | steps today |
| 15 | 2 | acceleration X in milli-g |
| 17 | 2 | acceleration Y in milli-g |
| 19 | 2 | acceleration Z in milli-g |
| 21 | 1 | battery percent |
| 22 | 2 | demo ECG/EKG millivolts |
| 24 | 1 | virtual X-ray status |
| 25 | 1 | virtual X-ray quality |
| 26 | 1 | flags |
| 27 | 5 | reserved |

Flags:

- bit 0: MAX30102 detected
- bit 1: MPU6050 detected
- bit 2: heart rate is synthetic (legacy firmware only; current firmware does not synthesize BPM)
- bit 3: ECG/EKG value is virtual demo input
- bit 4: X-ray status is virtual demo data

A heart-rate byte of `0` means no valid pulse is currently available. The
firmware reports zero when the MAX30102 is absent, no finger signal is
detected, or beat detection times out. Clients must not display zero as a
measured pulse.

The virtual X-ray characteristic sends 4 bytes:

| Byte | Meaning |
|---|---|
| 0 | status: `0` idle, `1` scanning, `2` complete |
| 1 | quality 0–100 |
| 2 | reserved |
| 3 | `1` = demo-only |

The virtual X-ray flow is deliberately not an X-ray image or diagnostic
measurement. A wearable band cannot safely generate diagnostic X-rays. The
Wokwi button/potentiometer only demonstrates a scan-status protocol for app
integration. A real product must use a separate certified imaging system and
clinical workflow.

## Mobile app

The production mobile app uses `lib/features/health/salomat_ble_protocol.dart`
and `salomat_ble_service.dart`. The Wokwi project also contains matching
reference files under `mobile/flutter/lib/`.

The mobile app:

1. Requests Bluetooth scan/connect permissions.
2. Scans for the `SALOMAT-BAND` service UUID.
3. Connects as the central and discovers the GATT profile.
4. Subscribes to Live, History, SOS and virtual X-ray notifications.
5. Decodes protocol v2 and displays steps, heart rate, SpO2, temperature,
   ECG/EKG demo voltage, battery, SOS and virtual X-ray status.
6. Offers a confirmed SOS test button that activates the band over BLE and
   sends an explicitly marked test notification to admin accounts and the
   patient's last completed-visit doctor when available. Physical button
   activations are forwarded as SOS alerts while the mobile app is connected.
   For a physical SOS, the app requests current location and sends it with the
   alert; the backend notifies admins, up to three nearest account-holding
   doctors within 50 km, and the last completed-visit doctor when that doctor
   has an account. The last-visit doctor is the fallback when location is
   unavailable.
   Admin notifications include patient account, phone, emergency-profile and
   location details; push previews omit those details. Neither flow is
   emergency dispatch.

The current prototype has no authenticated BLE pairing, secure enrollment,
per-device identity or persistent history. It is for development only.
