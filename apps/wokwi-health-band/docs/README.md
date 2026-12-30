# Build the Salomat Wokwi wrist-band prototype

This guide covers the current ESP32 simulator, its wiring, and a safe route
toward a physical prototype. The current hardware is a **bench-top development
demo**, not a finished wristband or medical device. Its readings and doctor
lookup must not be used for diagnosis, treatment, or emergency response.

## What is in this prototype

![Illustrated parts used by the prototype](assets/components.svg)

The Wokwi project models an ESP32 DevKit, MAX30102 pulse/SpO2/temperature
sensor, MPU6050 motion sensor, ECG/EKG demo input, virtual X-ray demo controls,
buttons and local alert outputs.
The drawings above are original schematics, not product photos or a PCB layout.

| Part | Purpose |
|---|---|
| ESP32 DevKit C V4 | Runs the Arduino firmware and connects to Wi-Fi |
| MAX30102 breakout | Optical pulse input; Wokwi may not produce a usable live signal |
| MPU6050 breakout | Acceleration-based motion and approximate step detection |
| Red momentary pushbutton | Long-press SOS demo input |
| Green momentary pushbutton | Adds one step for repeatable testing |
| ECG/EKG potentiometer | Virtual ECG/EKG demo waveform input |
| Virtual X-ray button | Starts a demo-only X-ray status flow |
| X-ray quality potentiometer | Sets virtual demo quality |
| Red LED and 220 Ω resistor | Local visual alert |
| Buzzer | Local audible alert |
| Breadboard, jumpers, USB cable | Required for a physical bench prototype; not a wearable enclosure |

## Wiring

![Prototype wiring map](assets/wiring.svg)

This table is the source-of-truth pin map for
[`diagram.json`](../diagram.json) and [`src/main.cpp`](../src/main.cpp).
`GND` is shared by all modules.

| ESP32 pin | Connect to | Notes |
|---|---|---|
| GPIO 21 | MAX30102 SDA and MPU6050 SDA | Shared I2C data line |
| GPIO 22 | MAX30102 SCL and MPU6050 SCL | Shared I2C clock line |
| 3V3 | Sensors and potentiometer VCC | Use compatible breakout boards |
| GND | Sensor grounds, potentiometer GND, button returns, LED cathode, buzzer pin 2 | Common ground |
| GPIO 13 | SOS button terminal 1 | Other switch terminal to GND; active-low, hold for 3 seconds |
| GPIO 14 | Step button terminal 1 | Other switch terminal to GND; one count per press |
| GPIO 35 | ECG/EKG demo potentiometer SIG | Virtual waveform input |
| GPIO 32 | Virtual X-ray demo button | Active-low |
| GPIO 33 | Virtual X-ray quality potentiometer SIG | Virtual quality input |
| GPIO 2 | 220 Ω resistor, then LED anode | LED cathode to GND; GPIO 2 is a boot-strapping pin |
| GPIO 27 | Buzzer pin 1 | Buzzer pin 2 to GND; use a transistor driver if a physical buzzer exceeds GPIO limits |

For a physical MAX30102, use a breakout with the required regulation and logic
level support. The bare sensor is not a 3.3 V module. Check the markings and
datasheet for the exact board you buy. Do not connect a LiPo cell directly to
the ESP32 or sensors; this prototype has no battery charger, protection,
power-path, or wearable power design.

## Build and run the simulator from scratch

### 1. Install the tools

1. Install [Visual Studio Code](https://code.visualstudio.com/).
2. In VS Code Extensions, install **PlatformIO IDE** and **Wokwi Simulator**.
3. Sign in to Wokwi if prompted. The private network gateway is needed only
   for talking from the simulated ESP32 to your local API.
4. Open a terminal at the repository root and confirm Docker Desktop is
   running.

PlatformIO downloads the ESP32 platform and libraries declared in
[`platformio.ini`](../platformio.ini) the first time it builds. Alternatively,
install PlatformIO Core with `python -m pip install platformio`.

### 2. Start the local backend and app

From the repository root, start the backend and its configured dependencies:

```powershell
docker compose up -d --build backend
docker compose ps backend
```

For a fresh checkout, follow the root README's `.env.example` setup before
starting Docker. Install Flutter and start an Android emulator before running
the app command below.

Use the development backend and a patient account that has a `SELF` family
profile. The dev seed account is documented in the root
[`README.md`](../../../README.md); its password can be overridden with
`DEV_SEED_PASSWORD`. Never use a production account.

Run the mobile app in the Android Studio emulator, signed in to that same
account:

```powershell
cd apps/mobile
flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1
```

The Android emulator uses `10.0.2.2` to reach the host computer. Wokwi is a
separate simulated device and must use `host.wokwi.internal`; these addresses
are not interchangeable.

### 3. Create local simulator credentials

From `apps/wokwi-health-band`, run the included PowerShell helper:

```powershell
.\scripts\configure-local.ps1
```

It prompts for the development account email and password, signs in to the
local API, and writes `include/secrets.h` with a fresh token and the Wokwi
gateway URL. If the account has multiple family profiles, choose one from the
local list; `SELF` is the default. The token is not printed.
For a non-default local API port, pass `-ApiBaseUrl`; for example:

```powershell
.\scripts\configure-local.ps1 -ApiBaseUrl http://localhost:8081/api/v1
```

If PowerShell blocks the script, launch a one-off process rather than changing
the machine-wide execution policy:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\configure-local.ps1
```

`include/secrets.h` is ignored by Git. The access token identifies the signed-in
account, and the selected profile ID chooses whose health history receives
measurements. Rerun the helper and rebuild/restart Wokwi when switching accounts
or family profiles, or after an HTTP 401/token expiry. Never commit or share
this file, screenshots of it, or firmware built with it: the token is compiled
into the local firmware image.

The checked-in [`secrets.example.h`](../include/secrets.example.h) is a blank
template. The helper is for local development only and intentionally does not
provision production device credentials.

### 4. Compile and start Wokwi

From `apps/wokwi-health-band`:

```powershell
python -m platformio run
```

Or use **PlatformIO: Build** in VS Code. This creates the firmware artifacts
referenced by [`wokwi.toml`](../wokwi.toml). Open `diagram.json`, then run
**Wokwi: Start Simulator** from the Command Palette. Open the serial monitor at
**115200 baud**.

For API uploads, enable **Wokwi Private IoT Gateway** in the Wokwi VS Code
extension. The gateway is what lets the simulated ESP32 resolve
`host.wokwi.internal` to your development machine. Without it, local sensor
simulation can still run, but API uploads and the nearby-doctor lookup will
fail. Do not route a production token through a simulator or public gateway.

### 5. Exercise the demo and see data in the app

- Place a finger gently on the MAX30102 model/sensor and keep still while it
  detects a pulse. Heart rate remains unavailable until valid beats are found;
  no potentiometer or fabricated BPM fallback is used.
- Press **Step test** once to increment the test counter and immediately upload
  the updated cumulative step count, or move the MPU6050 model to exercise its
  threshold-based step detection.
- Hold the red **SOS** button for three seconds. The ESP32 lights the LED,
  sounds the buzzer and sends a BLE SOS event.
- Turn the ECG/EKG potentiometer to change the virtual waveform.
- Press the virtual X-ray button to run the demo status flow. It does not
  produce an X-ray image or diagnostic result.
- In the signed-in mobile app, open **Health** and select the same family
  member. New readings appear automatically while the screen is open; each
  **Step test** press should update the displayed count within a few seconds.
  The latest `HEART_RATE` and `STEP_COUNT` readings should have source
  `WOKWI_SIMULATION`.

The firmware sends an initial zero step value at startup, uploads valid pulse
and oxygen readings plus motion-detected steps about once a minute, and uploads
button-driven test steps immediately. It skips pulse/oxygen uploads when the
sensor has no valid reading. Restarting Wokwi resets the in-memory step count.
The current step total is not stored per calendar day and does not roll over at
midnight.

## What the SOS demo does—and does not do

The long press is an on-device demonstration only. The firmware does **not**
create a server-side SOS event, notify the mobile app or a caregiver, call
emergency services, share a live device location, or book an appointment.
The doctor search uses hard-coded central Tashkent coordinates and a simple
demo pulse threshold; it is not clinical triage. Do not rely on it for safety.

The simulator connects to the API over local HTTP. CORS is a browser
cross-origin restriction and does not configure this ESP32 HTTP client; the
Wokwi private gateway and a reachable backend are the relevant requirements.

## Moving from simulator to a physical prototype

The current diagram can guide a **USB-powered breadboard test**, not a
wearable build. Assemble with power disconnected:

1. Put the ESP32 DevKit on a breadboard and identify its `3V3`, `GND`, GPIO 21,
   22, 13, 14, 2, and 27 labels.
2. Wire both sensor I2C buses in parallel on GPIO 21/22 and connect their
   power only after confirming the breakout's voltage specification.
3. Wire each normally-open button between its GPIO and GND. Firmware enables
   the internal pull-up, so no external pull-up is needed for this prototype.
4. Connect GPIO 2 through the 220 Ω resistor to the LED anode and return the
   cathode to GND. Connect the simulated buzzer between GPIO 27 and GND.
5. Inspect for shorts, power by USB, and run the same PlatformIO firmware only
   after confirming the real modules match the simulated pin labels.

The code detects beats from MAX30102 infrared samples and reports no heart
rate when the sensor is absent, no finger is detected, or beats time out. The
MPU6050 step algorithm is a simple acceleration threshold. Neither algorithm
has been validated for accuracy, fit, skin tone, motion, or clinical use. A
physical prototype needs sensor characterization and calibration against
appropriate reference equipment before any health claim.

## Production readiness: work still required

Do not treat the current simulator or bench circuit as production-ready. At a
minimum, plan and verify all of the following before a real-user release:

- **Product and clinical scope:** define intended use with qualified clinical
  and regulatory specialists; determine applicable device classification,
  approvals, labeling, and jurisdiction-specific requirements. Do not market
  simulated or unvalidated data as clinical measurements.
- **Electronics and enclosure:** design a custom PCB and antenna layout; select
  rated components; replace/review GPIO 2 and the direct buzzer output; add
  input protection, decoupling, battery fuel measurement, and robust reset
  behavior. Validate enclosure ingress protection, sweat/corrosion, skin
  contact materials, heat, drop, vibration, and long-term wear.
- **Battery and charging:** engineer battery protection, charge control,
  power-path, thermal limits, connector, and fault handling. Use a qualified
  cell and complete applicable transport and electrical safety testing (for
  example, UN 38.3 and relevant IEC standards). Do not charge a wearable while
  it is being worn unless the final design is assessed for that use.
- **Measurement validation:** test pulse and step performance across users,
  fit, movement, environment, skin tones, and battery states against
  appropriate reference devices. Set explicit accuracy and data-quality
  criteria, and identify sensor-off-skin or low-confidence readings.
- **Firmware security and reliability:** use per-device credentials, TLS with
  certificate verification, secure provisioning and revocation, key rotation,
  signed OTA updates, secure boot/flash encryption where supported, watchdogs,
  bounded retries, time synchronization, persistent counters, and tested
  recovery paths. Never bake a user JWT or shared secret into firmware.
- **Backend and emergency workflow:** add an authenticated, authorized,
  rate-limited SOS event API; idempotency; delivery acknowledgement; monitoring;
  and tested caregiver/emergency notification paths. Implement verified device
  location, consent, escalation and cancellation behavior, and clear failure
  handling. The current API flow is only measurement uploads plus a doctor
  search request.
- **Privacy and operations:** document consent, data minimization, retention,
  deletion, access controls, audit, incident response, backups, and support.
  Threat-model the device, mobile app, gateway, and backend together.
- **Manufacturing and release:** maintain a component/supplier list, software
  bill of materials, firmware release and rollback process, device identity
  tracking, production test fixtures, and quality records. Complete RF/EMC,
  electrical, battery, and applicable regulatory certification before sale.

## Troubleshooting

| Symptom | Check |
|---|---|
| `python -m platformio` is not found | Install PlatformIO Core or use the PlatformIO IDE build command |
| Wokwi cannot find firmware | Build from this project directory; check the artifact paths in `wokwi.toml` |
| Wi-Fi/API unavailable in Wokwi | Enable Private IoT Gateway; confirm backend port 8080 is reachable and the URL is `host.wokwi.internal`, not `10.0.2.2` |
| HTTP 401 from measurements | The short-lived token expired; rerun `configure-local.ps1`, rebuild, and restart the simulator |
| Health page does not show readings | Confirm the app and firmware use the same account/family profile; keep Health open and check for upload errors in the Wokwi serial monitor |
| MAX30102 or MPU6050 is not detected | Check common GND, 3.3 V compatibility, SDA/SCL wiring, and module labels; pulse stays unavailable when the MAX30102 cannot provide a signal |
| SOS only sounds locally | Confirm the mobile app is connected to the band, signed in and can reach the backend. Location permission is needed for the three-nearest-doctor route; without it, admins and the last-visit doctor are still notified when available. The system does not contact emergency services. |

For firmware and simulator behavior, see the project
[`README.md`](../README.md). For the app's local setup, see the repository
[`README.md`](../../../README.md).
