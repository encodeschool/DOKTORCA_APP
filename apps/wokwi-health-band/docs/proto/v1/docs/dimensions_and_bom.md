# Dimensions and prototype bill of materials

| Item | Nominal design value | Verification needed |
|---|---:|---|
| Main enclosure | 82 × 48 × 20 mm | Check wrist comfort and board clearance |
| Strap width | 20 mm | Match lug spacing and selected strap material |
| Strap thickness | 3.2 mm | Tune to TPU printer/material |
| ESP32 board envelope | 55 × 28 mm assumed | Measure exact DevKit and mounting holes |
| MPU6050 GY-521 | 21 × 16 mm assumed | Measure exact board |
| MAX30102 breakout | 16 × 16 mm assumed | Measure exact board and LED/sensor alignment |
| Optical aperture | 13.5 mm square | Must match clear window and optical layout |
| LiPo envelope | 40 × 30 mm assumed | Bay below ESP32 board; confirm cell thickness (nominal max 5.5 mm) |
| Lid screws | M2 | Confirm screw length and insert/threads |
| Strap hinge pins | 3.0–3.2 mm | Confirm pin diameter and lug fit |

## Mechanical BOM
- 1 × enclosure base (PETG)
- 1 × enclosure lid (PETG)
- 1 × sensor window retainer (black PETG/TPU)
- 1 × long strap (TPU)
- 1 × short strap/buckle section (TPU)
- 1 × strap keeper (TPU)
- 4 × M2 lid screws (length selected after fit check)
- 2 × strap hinge pins / spring bars (3.0–3.2 mm nominal)
- 1 × clear optical window insert (polycarbonate/acrylic; not 3D printed)
- 1 × opaque black silicone/TPU light gasket
- 1 × protected LiPo cell + compatible charger/protection circuit

The supplied CAD is a fit-starting point, not a production-ready drawing. Measure actual electronics before ordering or printing final parts.
