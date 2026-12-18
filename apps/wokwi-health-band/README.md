# Salomat wrist-band simulator

This Wokwi/ESP32 prototype demonstrates heart-rate sampling, step counting,
Wi-Fi uploads to the Salomat API, and a long-press SOS interaction. It is a
software prototype only: simulated readings are not medical measurements and
the doctor search is not clinical triage, a dispatch service, or an appointment.
Do not use it to assess a real person's health or as an emergency device.

For the full parts list, illustrated wiring map, local credential setup,
from-scratch simulator walkthrough, physical bench-build notes, and production
readiness checklist, see the [detailed build guide](docs/README.md).

## Run in Wokwi

1. Open this folder in VS Code with the Wokwi and PlatformIO extensions enabled.
2. Build the `esp32dev` PlatformIO environment (`pio run`).
3. Open `diagram.json` and start **Wokwi: Start Simulator**.
4. Open the serial monitor at 115200 baud.
5. Turn the BPM knob to simulate a pulse when the MAX30102 has no beat signal.
   The serial sample labels the source as `simulated` or `max30102`.
6. Tap **Step test** to add a test step, or manipulate the MPU6050 to simulate
   movement. Hold the red SOS button for three seconds to light the alert LED,
   sound the buzzer, and request nearby doctors.

The nearby-doctor lookup uses the existing public
`GET /api/v1/doctors/nearby` endpoint and the demo coordinates for central
Tashkent. A high/low demo pulse adds the existing `Cardiology` specialization
filter. This is illustrative routing logic, not a medical recommendation.

## Send readings to the signed-in app

The firmware uses the existing authenticated
`POST /api/v1/family/{memberId}/measurements` endpoint for `HEART_RATE` and
`STEP_COUNT`. The app's Health screen shows the most recently uploaded values
for the selected family member. Step totals reset when the simulator restarts;
this prototype does not implement a persistent midnight reset.

For a local test:

1. Start the backend on port `8080`, and sign into the mobile app using a
   development account.
2. Run `scripts/configure-local.ps1` and sign in with the development account
   that owns the test family. The helper gets a fresh access token and writes
   the local, Git-ignored `include/secrets.h`.
3. If the account has several family profiles, choose which one should receive
   readings; the helper defaults to the account's `SELF` profile.
4. Enable the **Wokwi Private IoT Gateway** in the Wokwi VS Code extension.
   This is required for the simulated ESP32 to reach
   `host.wokwi.internal:8080`. Do not send access tokens through Wokwi's public
   gateway.
5. Rebuild and restart the simulation. Sensor readings upload about once a
   minute; each **Step test** press immediately uploads the updated cumulative
   step count. While the mobile app's Health screen is open, it checks for new
   band readings automatically every few seconds. Holding SOS uploads a fresh
   sample and performs the doctor lookup.

The token belongs to the signed-in account; the selected profile ID determines
whose history receives measurements. Rerun the helper when switching accounts
or profiles and rebuild/restart the simulator. Tokens expire, so rerun it after
HTTP 401 as well. Never use a production account or token.

The current app/backend has no wearable SOS event or push-notification endpoint.
The three-second interaction therefore demonstrates an on-device alarm and
nearby-doctor lookup in the Wokwi serial monitor; it does not notify a person,
call emergency services, or place a booking. Implement and verify a secured SOS
workflow before treating this as a real safety feature.
