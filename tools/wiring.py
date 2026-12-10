"""Draws the fan controller wiring diagram with schemdraw.

usage: python3 wiring.py 2ch|4ch out.svg
"""
import sys
import schemdraw
import schemdraw.elements as elm

BOARDS = {
    "2ch": dict(
        title="2-channel fan controller: Wemos D1 mini (ESP8266)",
        mcu="Wemos\nD1 mini",
        pwm=["D6 (GPIO12)", "D5 (GPIO14)"],
        tach=["D7 (GPIO13)", "RX (GPIO3)"],
        sda="D2 (GPIO4)", scl="D1 (GPIO5)",
        up="D4 (GPIO2)", down="D3 (GPIO0)",
        oled="SSD1306 128x32 OLED",
        tach_note="internal pull-up",
    ),
    "4ch": dict(
        title="4-channel fan controller: ESP32-S3 DevKit",
        mcu="ESP32-S3\nDevKit",
        pwm=["GPIO4", "GPIO5", "GPIO6", "GPIO7"],
        tach=["GPIO12", "GPIO13", "GPIO17", "GPIO10"],
        sda="GPIO8", scl="GPIO9",
        up="GPIO1", down="GPIO2",
        oled="SH1106 1.3\" 128x64 OLED",
        tach_note="pull-up to 3.3V",
    ),
}

CH_PITCH = 4.5          # vertical space per channel
LEFT = ["5V", "GND", "3V3", "SDA", "SCL", "UP", "DOWN"]


def draw(board, out):
    b = BOARDS[board]
    n = len(b["pwm"])
    h = max(n * CH_PITCH, len(LEFT) * 2.2 + 1.0)

    right = []
    for i in range(n):
        right.append(elm.IcPin(name=b["pwm"][i], anchorname=f"pwm{i}", side="right"))
        right.append(elm.IcPin(name=b["tach"][i], anchorname=f"tach{i}", side="right"))
    left_names = ["5V", "GND", "3V3", b["sda"], b["scl"], b["up"], b["down"]]
    left = [elm.IcPin(name=nm, anchorname="p_" + LEFT[k].lower(), side="left")
            for k, nm in enumerate(left_names)]

    # IcPin lists run bottom to top; reverse so fan 1 and 5V are at the top
    right.reverse()
    left.reverse()

    with schemdraw.Drawing(file=out, show=False, transparent=False) as d:
        d.config(fontsize=11, unit=2.0, bgcolor="white")

        mcu = elm.Ic(pins=right + left, size=(7, h), edgepadW=0.5, edgepadH=0.5,
                     lblsize=14).label(b["mcu"], loc="top", fontsize=14)
        d.add(mcu)

        for i in range(n):
            ch = i + 1
            pwm = getattr(mcu, f"pwm{i}")
            tach = getattr(mcu, f"tach{i}")

            # GPIO -> 2.2k base resistor -> 2N2222 base, 10k base pull-down
            d.add(elm.Line().at(pwm).right(1.5))
            d.add(elm.Resistor().right(2.5).label("2.2kΩ", loc="top"))
            d.add(elm.Dot())
            d.push()
            d.add(elm.Resistor().down(1.6).label("10kΩ", loc="bottom"))
            d.add(elm.Ground())
            d.pop()
            d.add(elm.Line().right(0.6))
            q = elm.BjtNpn(circle=True).anchor("base").label(f"Q{ch}\n2N2222", loc="right", ofst=(-0.1, -0.6))
            d.add(q)
            d.add(elm.Ground().at(q.emitter))

            # collector -> fan pin 4 (PWM)
            d.add(elm.Line().at(q.collector).up(0.5))
            d.add(elm.Line().right(3.0))
            pwm_end = d.here
            d.add(elm.Line().right(1.0))
            fan_x = d.here[0]
            fan_top = d.here[1]

            # fan connector drawn as four labelled terminals
            pins = [("4  PWM", "blue"), ("3  TACH", "green"), ("2  +12V", "yellow"), ("1  GND", "black")]
            ys = [fan_top - k * 0.75 for k in range(4)]
            for (lbl, _), y in zip(pins, ys):
                d.add(elm.Dot(open=True).at((fan_x, y)))
                d.add(elm.Label().at((fan_x + 0.25, y)).label(lbl, loc="right", halign="left"))
            box_top = fan_top + 0.5
            box_bot = ys[-1] - 0.45
            x0, x1 = fan_x - 0.25, fan_x + 2.4
            for a, c in (((x0, box_top), (x1, box_top)), ((x1, box_top), (x1, box_bot)),
                         ((x1, box_bot), (x0, box_bot)), ((x0, box_bot), (x0, box_top))):
                d.add(elm.Line().at(a).to(c).linewidth(1.2))
            d.add(elm.Label().at((fan_x + 1.05, box_top + 0.15)).label(f"FAN {ch} (4-pin)", loc="top", fontsize=11))

            # +12V and GND to the fan
            d.add(elm.Line().at((fan_x, ys[2])).left(0.6))
            d.add(elm.Label().label("+12V", loc="left", halign="right", fontsize=10))
            d.add(elm.Line().at((fan_x, ys[3])).left(0.3))
            d.add(elm.Ground())

            # tach -> GPIO
            tx = fan_x - 2.2
            d.add(elm.Line().at((fan_x, ys[1])).left(fan_x - tx))
            d.add(elm.Line().at((tx, ys[1])).to((tx, tach[1])))
            d.add(elm.Line().at((tx, tach[1])).to(tach).label(f"tach ({b['tach_note']})", loc="bottom", fontsize=9))

        # power, display and buttons on the left side
        def stub(pin, length=1.5):
            p = getattr(mcu, "p_" + pin)
            d.add(elm.Line().at(p).left(length))
            return d.here

        stub("5v")
        d.add(elm.Label().label("5V from Mini560 buck converter (12V→5V)", loc="left", halign="right"))
        stub("gnd", 0.8)
        d.add(elm.Ground())
        stub("3v3")
        d.add(elm.Label().label(f"{b['oled']}: VCC", loc="left", halign="right"))
        stub("sda")
        d.add(elm.Label().label("OLED: SDA", loc="left", halign="right"))
        stub("scl")
        d.add(elm.Label().label("OLED: SCL", loc="left", halign="right"))
        for key, name in (("up", "UP button"), ("down", "DOWN button")):
            stub(key, 0.8)
            d.add(elm.Button().left(1.6).label(name, loc="top", fontsize=10))
            d.add(elm.Ground())

        bb = d.get_bbox()
        d.add(elm.Label().at(((bb.xmin + bb.xmax) / 2, bb.ymax + 0.8))
              .label(b["title"], fontsize=15))
        d.add(elm.Label().at(((bb.xmin + bb.xmax) / 2, bb.ymin - 0.6))
              .label("All grounds are common: 12V supply, buck converter, MCU, OLED and fans. "
                     "The transistor inverts the PWM signal; the sketch compensates.", fontsize=10))


if __name__ == "__main__":
    draw(sys.argv[1], sys.argv[2])
