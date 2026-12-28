# Wokwi wiring pinout

| ESP32 DevKit C v4 | Connects to |
|---|---|
| GPIO21 | MAX30102 SDA and MPU6050 SDA |
| GPIO22 | MAX30102 SCL and MPU6050 SCL |
| 3V3 | MAX30102 VIN and MPU6050 VCC |
| GND | Both sensor grounds, both button grounds, LED cathode, buzzer negative, demo potentiometer grounds |
| GPIO13 | SOS button left terminal; other side to GND |
| GPIO14 | Step button left terminal; other side to GND |
| GPIO35 | ECG/EKG demo potentiometer SIG |
| GPIO32 | Virtual X-ray demo button; other terminal to GND |
| GPIO33 | Virtual X-ray quality potentiometer SIG |
| GPIO2 | 220 ohm resistor -> LED anode |
| GPIO27 | Buzzer positive |

GPIO35 and GPIO33 are ADC inputs. GPIO32 is an active-low button. The
ECG/EKG and X-ray inputs are virtual demo controls; they are not diagnostic
medical sensors. Heart rate comes only from the MAX30102 optical sensor; there
is no potentiometer fallback.
