# Wokwi wiring pinout

| ESP32 DevKit C v4 | Connects to |
|---|---|
| GPIO21 | MAX30102 SDA and MPU6050 SDA |
| GPIO22 | MAX30102 SCL and MPU6050 SCL |
| 3V3 | MAX30102 VIN and MPU6050 VCC |
| GND | Both sensor grounds, both button grounds, LED cathode, buzzer negative, potentiometer GND |
| GPIO13 | SOS button left terminal; other side to GND |
| GPIO14 | Step button left terminal; other side to GND |
| GPIO34 | Potentiometer SIG |
| GPIO2 | 220 ohm resistor -> LED anode |
| GPIO27 | Buzzer positive |

GPIO34 is input-only and is used only for analog input. Both I2C sensors share the same bus.
