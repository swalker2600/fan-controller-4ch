# fan-controller-4ch

A 4-channel controller for standard 4-wire PC fans, built on an ESP32-S3 DevKit. Set each fan's speed with the two buttons on the case or from a web page on your phone. The OLED and the web page show each fan's duty cycle and measured RPM, and the settings survive a power loss.

Part of the [Vortex Cooler](https://github.com/swalker2600/vortex-cooler) project.

There is also a smaller [2-channel version](https://github.com/swalker2600/fan-controller-2ch) for the Wemos D1 mini (ESP8266).

![license](https://img.shields.io/badge/license-GPLv3-blue)

| | |
|---|---|
| ![Finished controller](images/photo-front.jpg) | ![Inside the enclosure](images/photo-inside.jpg) |
| **Finished controller**: RPM and duty for all four fans on the 1.3" OLED. | **Inside**: driver board, power and XT60 in the base, ESP32-S3 and OLED in the lid. |
| ![Driver board](images/photo-driver-board.jpg) | ![ESP32-S3 in the lid](images/photo-mcu-lid.jpg) |
| **Driver board**: one 2N2222 and two resistors per fan, with screw terminals for the fans and power. | **ESP32-S3 DevKit** on a screw-terminal breakout, with the OLED and buttons in the lid. |

## Enclosure

The case is a hinged box made with [HDHingeBox](https://github.com/swalker2600/HDHingeBox): magnet closure, a mount for the 1.3" OLED, two 12 mm buttons, a labelled XT60 power inlet and four numbered fan cable slots on the back, and a USB opening on the side for programming.

| | | |
|---|---|---|
| ![Closed](images/render-closed.png) | ![Back](images/render-back.png) | ![Print layout](images/render-print.png) |
| Closed | Back: XT60 power and fan cable slots | Laid out for printing |

- [`scad/fan-controller-4ch-enclosure.scad`](scad/fan-controller-4ch-enclosure.scad) is the OpenSCAD source. It includes the [HDHingeBox](https://github.com/swalker2600/HDHingeBox) library, so install that first: clone it and link it into your OpenSCAD library folder as `HDHingeBox` (see the HDHingeBox README).
- [`stl/fan-controller-4ch-enclosure.stl`](stl/fan-controller-4ch-enclosure.stl) is ready to print (lid and base laid out side by side).

## Wiring

![Wiring diagram](images/wiring.svg)

Each channel has the same small driver. The ESP32-S3's PWM pin drives a 2N2222 through a 2.2 kΩ base resistor, with a 10 kΩ resistor from the base to ground so the fan runs at full speed if the board is off or resetting. The transistor's collector goes to the fan's PWM wire and pulls it low; the fan has its own pull-up on that wire. Because the transistor inverts the signal, the sketch writes the inverse duty to the pin.

The tach wire goes to an input pin with a pull-up to 3.3 V. Never pull the tach line up to 5 V or 12 V; the ESP32-S3's pins are not 5 V tolerant.

### Pins

| Fan | PWM GPIO (via 2N2222) | Tach GPIO |
|---|---|---|
| 1 | 4 | 12 |
| 2 | 5 | 13 |
| 3 | 6 | 17 |
| 4 | 7 | 10 |

| Function | GPIO |
|---|---|
| OLED SDA | 8 |
| OLED SCL | 9 |
| UP button (to GND) | 1 |
| DOWN button (to GND) | 2 |

### 4-pin fan connector

| Pin | Usual wire color | Signal |
|---|---|---|
| 1 | black | GND |
| 2 | yellow | +12 V |
| 3 | green | tach |
| 4 | blue | PWM (25 kHz) |

## Parts

- ESP32-S3 DevKit (mine sits on a screw-terminal breakout board)
- SH1106 1.3" 128x64 I2C OLED (an SSD1306 128x64 works with a one-line change)
- 2 × 12 mm momentary push buttons
- 4 × 2N2222 NPN transistors
- 4 × 2.2 kΩ resistors
- 4 × 10 kΩ resistors
- Small perfboard (I used an ElectroCookie 52 × 82 mm board) and screw terminals
- Mini560 buck converter (5 V output version) to power the ESP32-S3 from the 12 V supply
- XT60 male connector and a 12 V supply for the fans
- 4 × 6 mm magnets and M3 screws for the hinges (see HDHingeBox)

## Software

The sketch is in [`arduino/fan-controller-4wire-4ch`](arduino/fan-controller-4wire-4ch).

1. Install the ESP32 board package, version 3.x, in the Arduino IDE.
2. Install **U8g2** from the Library Manager.
3. Copy `secrets.h.example` to `secrets.h` and fill in your Wi-Fi network. `secrets.h` is not committed.
4. Check the network settings at the top of the sketch. By default the controller uses the static IP `192.168.8.53` (gateway and DNS `192.168.8.1`, subnet `255.255.255.0`). Change `STATIC_IP` and the others to suit your network, or set `USE_STATIC_IP` to `0` to get an address from DHCP instead.
5. Select **ESP32S3 Dev Module** and upload.

### Updates over Wi-Fi

1. Add `#define OTA_PASSWORD "your-update-password"` to `secrets.h`. Without that line, updates over Wi-Fi are off.
2. Upload once over USB. Use a partition scheme with two app slots, like the default one. "Huge APP" and "No OTA" schemes don't work.
3. From then on, pick the `fan-controller` network port in the Arduino IDE and upload as usual. It asks for the password.

The fans keep their speed during an update and run at full speed for a moment while the board restarts. If an update fails, the old firmware keeps running.

## Using it

| Buttons | Action |
|---|---|
| UP | raise the selected fan by 5% |
| DOWN | lower the selected fan by 5% |
| UP + DOWN | select the next fan |

The OLED shows one line per fan: `>1 1410/ 40%` means fan 1 is selected, spinning at 1410 RPM, at 40% duty.

Once it joins your Wi-Fi it is at http://192.168.8.53 (or the address you set; with DHCP, the serial monitor at 115200 baud prints the address it got). Open it in a browser for a slider per fan.

| Endpoint | |
|---|---|
| `GET /` | control page |
| `GET /status` | JSON with the IP, selected fan, and RPM and duty for each fan |
| `POST /set?fan=N&duty=D` | set fan N (0-based) to D% (0–100 in 5% steps) |

## License

GPL v3. See [LICENSE](LICENSE).
