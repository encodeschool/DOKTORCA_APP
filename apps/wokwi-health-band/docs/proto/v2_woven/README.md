# SALOMAT woven magnetic sensor wristband — concept CAD V1

This model adapts the uploaded reference's visual language: dark woven elastic textile, flared end adapters, and a central black magnetic-style clasp/pod. It is a parametric concept, not a dimensionally verified replica of the commercial strap.

## Files
- `cad/salomat_woven_band.scad` — editable parametric OpenSCAD source (millimetres).
- `stl/pod_base.stl` / `.3mf` — lower electronics/sensor enclosure.
- `stl/pod_lid.stl` / `.3mf` — removable cover.
- `stl/sensor_retainer.stl` / `.3mf` — optical window retaining ring.
- `stl/strap_adapter.stl` / `.3mf` — generic strap end adapter; print two.
- `stl/clasp_slider.stl` / `.3mf` — slider/magnet carrier concept.
- `stl/assembly.stl` — visual assembly mesh only; not a single-piece print.
- `preview/assembly.obj`, `preview/assembly.glb`, `preview/assembly.3mf` — visualization formats.

## Reference-inspired design
- Woven strap width: 22 mm nominal. The textile itself should be purchased or woven; it is not represented as a flexible printable strap.
- Central pod: 48 × 30 × 12 mm nominal, no display.
- Optical aperture: 14 mm nominal, with a recessed seat for a clear window and light-blocking gasket.
- Clasp slider includes two nominal 8.3 mm diameter × 2.4 mm deep magnet pockets for 8 × 2 mm magnets. Confirm polarity and retention before use.
- Adapter geometry is generic and requires matching to the actual strap width and end hardware. It is not Apple Watch proprietary hardware and is not guaranteed to fit Apple Watch lugs.

## Print suggestions
- Pod base/lid/adapters: PETG or PA12; 0.2 mm layers, 3–4 perimeters, 30–40% infill.
- Sensor retainer and slider: PETG/PA12. Use TPU only for soft comfort/gasket parts.
- Use M2 screws/inserts only after checking hole fit on a small test print.
- Do not print or wear the battery inside the enclosure until clearances, insulation, charging and temperature have been checked.

## Critical fit checks before printing final parts
1. Measure the actual ESP32 board, battery, charger and sensor breakout. The pod cavity is a provisional envelope, not guaranteed to fit every DevKit or battery.
2. Confirm MAX30102 module position and optical window thickness/transmission at red and IR wavelengths. Use a black silicone light seal against skin.
3. Confirm the actual textile strap thickness and magnetic clasp geometry.
4. This model is not waterproof, biocompatible-certified or medically validated. Do not use it as a medical or emergency-response device.

## Editing
Open the SCAD file in OpenSCAD. Change `strap_w`, `pod_x`, `pod_y`, `pod_z`, and `optical_d` near the top. Set `PART` to `pod_base`, `pod_lid`, `sensor_retainer`, `strap_adapter`, `clasp_slider`, or `assembly` to export a component.
