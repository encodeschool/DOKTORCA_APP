# SALOMAT Sensor-Only Smart Health Wristband — Prototype CAD

This package contains a parametric OpenSCAD model, printable STL parts, STEP solids, and a preview.

## Design envelope
- Enclosure: 82 × 48 × 20 mm (prototype, intentionally roomy)
- Strap width: 20 mm, adjustable perforated long strap + short buckle strap
- Electronics assumed: ESP32 DevKit V1 / ESP-WROOM-32 dev board (~55 × 28 mm), GY-521 MPU6050 (~21 × 16 mm), MAX30102 breakout (~16 × 16 mm), slim LiPo (~40 × 30 mm)
- Optical aperture: 13.5 mm nominal, with a separate retaining bezel for a clear optical window
- No display

## Files
- `cad/salomat_wristband.scad` — editable parametric source; set `part` to `base`, `lid`, `sensor_bezel`, `strap_long`, `strap_short`, `keeper`, `test_coupon`, or `assembly`.
- `stl/` — individual printable parts and assembly STL.
- `step/` — neutral STEP solids for CAD workflows.
- `preview/` — rendered assembly preview.
- `docs/` — dimensional notes and assembly guide.

## Important fit and safety notes
This is a first-pass mechanical prototype, not a validated medical-device enclosure. Actual breakout board outlines, mounting-hole positions, USB connector location, battery dimensions, and cable routing vary by supplier. Measure the exact purchased parts and revise the parameters/cut-outs before printing the final enclosure. The USB-C opening and ESP32 board mounting pattern are provisional.

The MAX30102 must have a clear optical window and a soft, opaque light seal around the sensor. Do not print the optical window in opaque material. Use a clear insert (e.g. clear polycarbonate/acrylic) and a black silicone/TPU gasket. The sensor should contact skin gently without excessive pressure.

Use a protected LiPo cell and a suitable charger/protection circuit. Do not enclose or charge an unprotected cell. Keep the battery away from sharp edges and allow for swelling; discontinue use if the cell swells or heats. This prototype is for engineering experimentation only, not diagnosis or emergency monitoring.

## Suggested print settings
- Enclosure base/lid/bezel: PETG, 0.20 mm layers, 3–4 walls, 25–35% infill.
- Strap/keeper: TPU 95A, 0.20 mm layers, 3–4 walls, 100% infill or suitable flexible profile.
- Print a test coupon first. Use M2 screws and appropriate hinge pins/rods for the strap lugs.

## Assembly concept
1. Fit a clear window into the sensor aperture and seal its perimeter with an opaque soft gasket.
2. Mount the MAX30102 breakout directly behind the window, aligned to the skin-facing side.
3. Mount the ESP32 and MPU6050 on insulated standoffs; secure the battery in a padded pocket/retainer after verifying its exact size.
4. Route the USB charging access and SOS button to the actual board/circuit positions; the current cut-outs are placeholders.
5. Attach the straps using 3.0–3.2 mm hinge pins or spring bars compatible with the lug geometry.
6. Close the lid with M2 screws after checking wire clearance and ensuring no component is pinched.

## CAD regeneration
Open `cad/salomat_wristband.scad` in OpenSCAD. Change `part` near the top to select a component, then render (F6) and export STL. The STEP files in this package are independent neutral solids generated from the same nominal dimensions.
