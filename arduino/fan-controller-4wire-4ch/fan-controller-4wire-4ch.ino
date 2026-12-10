#include <Arduino.h>
#include <Wire.h>
#include <U8g2lib.h>
#include <Preferences.h>
#include <WiFi.h>
#include <WebServer.h>

/* 
This is a 4 channel fan controller for 4-wire fans for the esp32-s3 dev baords.
There is also a 2 channel version that uses the esp8266 wemos D1 mini board.
It allows you to control the speed via the case buttons or via wifi.  It stores
your speed settings in non-volatile memory and retores them after power loss.  
It displays the current fan settings (PWM %) and speed (RPM) on the OLED display
and on the website.

It was built for an esp32-s3 board, but any board with wifi and enough pins will
work with minor changes.

You need 4 PWM pins for the speed control and 4 interrupt capable pins to 
measure the current speed as well as two pins for the I2C
display.

You need to change the wifi essid name and password below to match your local
wifi network.

Hardware Needed-
	1 esp32-s3 (4 channels) or wemos d1 mini esp-8266 (2 channels)
	1 oled display (SH1106 OLED128x64 for 4 channel or SSD1306 OLED 128x32 for 2 channel)
	2 12mm momentary push buttons
	4 2.2kOhm resistors
	4 10kOhm resistors
	1 small pref board 52x82 - I used a ElectroCookie 
	
	I used the SH1106 oled 1.3" on the 4 channel, but if you change the oled 
	constructor below you could use the ssd1306 display.
	
	You need to make a small board with 1 transistor and two resistors per 
	channel to isolate you PWM pins from the fan's PWM wire.  I used one 2.2 
	kOhm and one 10 kOhm resistor per channel and one 2n2222 NPN transistor.  

	You could also use one other resistor for a pullup on the tach wire, but I 
	just used the built-in INPUT_PULLUP mode of the esp board and it worked fine
	for me. If your tach reading is unstable place a resistor between vcc and 
	the tach wire.

	I'll include a picture of my 2 channel board because it's less clutered.  
	It's the same thing for each channel.
*/

constexpr uint8_t NUM_FANS = 4;

// Wi-Fi network
const char* WIFI_SSID = "YOURSSID";
const char* WIFI_PASSWORD = "YOURPASSWORD";

// Example ESP32-S3 DevKit GPIO assignments
constexpr uint8_t SDA_PIN = 8;
constexpr uint8_t SCL_PIN = 9;

const uint8_t PWM_PINS[NUM_FANS] = {4, 5, 6, 7};

// Fans 1 and 2 changed from GPIO 15 and 16 to GPIO 12 and 13.
const uint8_t TACH_PINS[NUM_FANS] = {12, 13, 17, 10}; // 10 was 18

constexpr uint8_t UP_BUTTON_PIN = 1;
constexpr uint8_t DOWN_BUTTON_PIN = 2;

// Change if your fan's specification says otherwise.
const uint8_t PULSES_PER_REV[NUM_FANS] = {2, 2, 2, 2};

constexpr uint32_t PWM_FREQUENCY = 25000;
constexpr uint8_t PWM_RESOLUTION = 8;
constexpr uint32_t RPM_SAMPLE_MS = 1000;
constexpr uint8_t DUTY_STEP = 5;
constexpr uint32_t CHORD_WINDOW_MS = 100;
constexpr uint32_t WIFI_RETRY_MS = 10000;

uint8_t dutyPercent[NUM_FANS] = {50, 50, 50, 50};

U8G2_SH1106_128X64_NONAME_F_HW_I2C oled(
    U8G2_R0, U8X8_PIN_NONE);

Preferences preferences;
constexpr char PREF_NAMESPACE[] = "fancontrol";

WebServer server(80);

volatile uint32_t tachPulses[NUM_FANS] = {0, 0, 0, 0};
uint32_t measuredRPM[NUM_FANS] = {0, 0, 0, 0};

uint8_t selectedFan = 0;
uint32_t lastSampleMs = 0;
uint32_t lastWiFiAttemptMs = 0;
bool httpServerStarted = false;

// A single button press waits briefly in case both buttons are pressed.
uint8_t pendingButton = 0;  // 0 = none, 1 = up, 2 = down
uint32_t pendingButtonAt = 0;

struct Button {
  uint8_t pin;
  bool lastRaw;
  bool stable;
  bool pressedEvent;
  uint32_t changedAt;
};

Button upButton   = {UP_BUTTON_PIN, HIGH, HIGH, false, 0};
Button downButton = {DOWN_BUTTON_PIN, HIGH, HIGH, false, 0};
bool comboHandled = false;

// Web page served from flash.
const char INDEX_HTML[] PROGMEM = R"rawliteral(
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Fan Controller</title>
  <style>
    :root {
      color-scheme: dark;
      font-family: system-ui, sans-serif;
    }
    body {
      max-width: 760px;
      margin: 0 auto;
      padding: 16px;
      background: #10151c;
      color: #edf2f7;
    }
    h1 { margin-bottom: 4px; }
    #network { color: #aab7c4; margin-bottom: 18px; }
    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(230px, 1fr));
      gap: 12px;
    }
    .card {
      padding: 16px;
      background: #1b2530;
      border: 2px solid #344252;
      border-radius: 12px;
    }
    .card.selected { border-color: #42c8a5; }
    .card h2 { margin: 0 0 12px; font-size: 1.15rem; }
    .selected-label { color: #42c8a5; font-size: 0.8rem; }
    .reading { font-size: 1.2rem; margin: 8px 0; }
    .duty { font-weight: 700; }
    input[type=range] { width: 100%; margin: 14px 0; }
    .hint, #message { color: #aab7c4; font-size: 0.9rem; }
  </style>
</head>
<body>
  <h1>Fan Controller</h1>
  <div id="network">Connecting to controller…</div>
  <div class="grid" id="fans"></div>
  <p class="hint">Changes are applied when you release a slider.</p>
  <div id="message"></div>

  <script>
    const fanContainer = document.getElementById('fans');
    const networkLabel = document.getElementById('network');
    const messageLabel = document.getElementById('message');
    const sliders = [];
    const rpmLabels = [];
    const dutyLabels = [];
    const cards = [];
    let activeSlider = -1;

    for (let i = 0; i < 4; i++) {
      const card = document.createElement('section');
      card.className = 'card';
      card.innerHTML =
        '<h2>Fan ' + (i + 1) +
        ' <span class="selected-label"></span></h2>' +
        '<div class="reading">Speed: <span class="rpm">--</span> RPM</div>' +
        '<div class="reading">Duty: <span class="duty">--</span></div>' +
        '<input type="range" min="0" max="100" step="5" value="50" ' +
        'aria-label="Fan ' + (i + 1) + ' duty cycle">' +
        '<div class="hint">Drag to set 0–100%</div>';

      fanContainer.appendChild(card);

      const slider = card.querySelector('input');
      const dutyLabel = card.querySelector('.duty');

      slider.addEventListener('input', () => {
        activeSlider = i;
        dutyLabel.textContent = slider.value + '%';
        messageLabel.textContent = 'Release the slider to apply the setting.';
      });

      slider.addEventListener('change', async () => {
        const duty = Number(slider.value);
        messageLabel.textContent = 'Applying Fan ' + (i + 1) + ' setting…';

        try {
          const response = await fetch(
            '/set?fan=' + i + '&duty=' + duty,
            { method: 'POST', cache: 'no-store' }
          );

          if (!response.ok) {
            throw new Error('Controller returned HTTP ' + response.status);
          }

          messageLabel.textContent = 'Fan ' + (i + 1) + ' updated.';
        } catch (error) {
          messageLabel.textContent = 'Could not apply setting: ' + error.message;
        }

        activeSlider = -1;
        refreshStatus();
      });

      cards.push(card);
      sliders.push(slider);
      rpmLabels.push(card.querySelector('.rpm'));
      dutyLabels.push(dutyLabel);
    }

    async function refreshStatus() {
      try {
        const response = await fetch('/status', { cache: 'no-store' });
        if (!response.ok) throw new Error('HTTP ' + response.status);

        const data = await response.json();
        networkLabel.textContent = 'Connected — ' + data.ip;

        for (let i = 0; i < data.fans.length; i++) {
          const fan = data.fans[i];

          rpmLabels[i].textContent = fan.rpm;
          cards[i].classList.toggle('selected', i === data.selected);
          cards[i].querySelector('.selected-label').textContent =
            (i === data.selected) ? ' SELECTED' : '';

          // Don't overwrite the slider while the user is dragging it.
          if (activeSlider !== i) {
            sliders[i].value = fan.duty;
            dutyLabels[i].textContent = fan.duty + '%';
          }
        }
      } catch (error) {
        networkLabel.textContent = 'Controller unavailable; retrying…';
      }
    }

    refreshStatus();
    setInterval(refreshStatus, 1000);
  </script>
</body>
</html>
)rawliteral";

// Tach interrupt routines
void ARDUINO_ISR_ATTR tach0ISR() { tachPulses[0]++; }
void ARDUINO_ISR_ATTR tach1ISR() { tachPulses[1]++; }
void ARDUINO_ISR_ATTR tach2ISR() { tachPulses[2]++; }
void ARDUINO_ISR_ATTR tach3ISR() { tachPulses[3]++; }

void (*tachISRs[NUM_FANS])() = {
  tach0ISR, tach1ISR, tach2ISR, tach3ISR
};

void loadSettings() {
  uint8_t savedDuty[NUM_FANS] = {50, 50, 50, 50};

  if (!preferences.begin(PREF_NAMESPACE, true)) {
    Serial.println("Could not open saved settings; using defaults.");
    return;
  }

  if (preferences.getBytesLength("duty") == sizeof(savedDuty)) {
    if (preferences.getBytes("duty", savedDuty, sizeof(savedDuty))
        == sizeof(savedDuty)) {
      for (uint8_t i = 0; i < NUM_FANS; i++) {
        if (savedDuty[i] <= 100 &&
            savedDuty[i] % DUTY_STEP == 0) {
          dutyPercent[i] = savedDuty[i];
        }
      }
    }
  }

  uint8_t savedSelection = preferences.getUChar("selected", 0);
  if (savedSelection < NUM_FANS) {
    selectedFan = savedSelection;
  }

  preferences.end();
}

void saveSettings() {
  if (!preferences.begin(PREF_NAMESPACE, false)) {
    Serial.println("Could not open settings for saving.");
    return;
  }

  size_t dutyBytes =
      preferences.putBytes("duty", dutyPercent, sizeof(dutyPercent));
  size_t selectionBytes =
      preferences.putUChar("selected", selectedFan);

  if (dutyBytes != sizeof(dutyPercent) || selectionBytes != 1) {
    Serial.println("Could not save all settings.");
  }

  preferences.end();
}

// NPN transistor driver inverts the signal:
// GPIO HIGH pulls the fan PWM wire LOW.
void writeFanDuty(uint8_t fan) {
  uint32_t fanDuty =
      ((uint32_t)dutyPercent[fan] * 255 + 50) / 100;

  uint32_t transistorDuty = 255 - fanDuty;
  ledcWrite(PWM_PINS[fan], transistorDuty);
}

void updateButton(Button &button, uint32_t now) {
  button.pressedEvent = false;

  bool raw = digitalRead(button.pin);

  if (raw != button.lastRaw) {
    button.lastRaw = raw;
    button.changedAt = now;
  }

  // 30 ms debounce
  if ((now - button.changedAt >= 30) && raw != button.stable) {
    button.stable = raw;

    // INPUT_PULLUP: LOW means pressed.
    if (button.stable == LOW) {
      button.pressedEvent = true;
    }
  }
}

void updateRPM(uint32_t now) {
  uint32_t elapsedMs = now - lastSampleMs;
  if (elapsedMs < RPM_SAMPLE_MS) {
    return;
  }

  lastSampleMs = now;

  uint32_t pulses[NUM_FANS];

  noInterrupts();
  for (uint8_t i = 0; i < NUM_FANS; i++) {
    pulses[i] = tachPulses[i];
    tachPulses[i] = 0;
  }
  interrupts();

  for (uint8_t i = 0; i < NUM_FANS; i++) {
    if (PULSES_PER_REV[i] > 0) {
      measuredRPM[i] = (uint32_t)(
          (pulses[i] * 60000.0f) /
          (PULSES_PER_REV[i] * (float)elapsedMs));
    }
  }
}

void drawDisplay() {
  char line[24];

  oled.clearBuffer();
  oled.setFont(u8g2_font_5x7_tf);

  oled.drawStr(0, 9, "FAN  RPM / DUTY");

  for (uint8_t i = 0; i < NUM_FANS; i++) {
    snprintf(line, sizeof(line), "%c%d %4lu/%3u%%",
             (i == selectedFan) ? '>' : ' ',
             i + 1,
             (unsigned long)measuredRPM[i],
             dutyPercent[i]);

    oled.drawStr(0, 21 + (i * 10), line);
  }

  oled.drawStr(0, 63, "UP/DN: 5%  BOTH: NEXT");
  oled.sendBuffer();
}

void increaseSelectedDuty() {
  uint8_t oldDuty = dutyPercent[selectedFan];

  if (dutyPercent[selectedFan] <= 100 - DUTY_STEP) {
    dutyPercent[selectedFan] += DUTY_STEP;
  } else {
    dutyPercent[selectedFan] = 100;
  }

  if (dutyPercent[selectedFan] != oldDuty) {
    writeFanDuty(selectedFan);
    saveSettings();
    drawDisplay();
  }
}

void decreaseSelectedDuty() {
  uint8_t oldDuty = dutyPercent[selectedFan];

  if (dutyPercent[selectedFan] >= DUTY_STEP) {
    dutyPercent[selectedFan] -= DUTY_STEP;
  } else {
    dutyPercent[selectedFan] = 0;
  }

  if (dutyPercent[selectedFan] != oldDuty) {
    writeFanDuty(selectedFan);
    saveSettings();
    drawDisplay();
  }
}

bool parseUnsignedArgument(const String &text, int &value) {
  if (text.length() == 0) {
    return false;
  }

  for (size_t i = 0; i < text.length(); i++) {
    if (text[i] < '0' || text[i] > '9') {
      return false;
    }
  }

  value = text.toInt();
  return true;
}

void handleRoot() {
  server.sendHeader("Cache-Control", "no-store");
  server.send_P(200, "text/html", INDEX_HTML);
}

void handleStatus() {
  String json;
  json.reserve(220);

  json = "{\"ip\":\"";
  json += WiFi.localIP().toString();
  json += "\",\"selected\":";
  json += String(selectedFan);
  json += ",\"fans\":[";

  for (uint8_t i = 0; i < NUM_FANS; i++) {
    if (i > 0) {
      json += ",";
    }

    json += "{\"rpm\":";
    json += String((unsigned long)measuredRPM[i]);
    json += ",\"duty\":";
    json += String(dutyPercent[i]);
    json += "}";
  }

  json += "]}";

  server.sendHeader("Cache-Control", "no-store");
  server.send(200, "application/json", json);
}

void handleSet() {
  if (!server.hasArg("fan") || !server.hasArg("duty")) {
    server.send(400, "text/plain", "Required: fan and duty");
    return;
  }

  int fanIndex;
  int newDuty;

  if (!parseUnsignedArgument(server.arg("fan"), fanIndex) ||
      !parseUnsignedArgument(server.arg("duty"), newDuty)) {
    server.send(400, "text/plain", "fan and duty must be numbers");
    return;
  }

  if (fanIndex < 0 || fanIndex >= NUM_FANS ||
      newDuty < 0 || newDuty > 100 ||
      newDuty % DUTY_STEP != 0) {
    server.send(400, "text/plain",
                "Fan must be 0-3; duty must be 0-100 in 5% steps");
    return;
  }

  bool changed =
      (selectedFan != (uint8_t)fanIndex) ||
      (dutyPercent[fanIndex] != (uint8_t)newDuty);

  selectedFan = (uint8_t)fanIndex;
  dutyPercent[fanIndex] = (uint8_t)newDuty;

  writeFanDuty(fanIndex);

  if (changed) {
    saveSettings();
  }

  drawDisplay();

  server.send(200, "text/plain", "OK");
}

void handleNotFound() {
  server.send(404, "text/plain", "Not found");
}

void setupWebServerRoutes() {
  server.on("/", HTTP_GET, handleRoot);
  server.on("/status", HTTP_GET, handleStatus);
  server.on("/set", HTTP_POST, handleSet);
  server.onNotFound(handleNotFound);
}

void serviceWiFiAndWebServer() {
  uint32_t now = millis();

  if (WiFi.status() == WL_CONNECTED) {
    if (!httpServerStarted) {
      server.begin();
      httpServerStarted = true;

      Serial.print("Web interface: http://");
      Serial.println(WiFi.localIP());
    }

    server.handleClient();
  } else {
    if (httpServerStarted) {
      server.stop();
      httpServerStarted = false;
      Serial.println("Wi-Fi disconnected; web server stopped.");
    }

    if (now - lastWiFiAttemptMs >= WIFI_RETRY_MS) {
      lastWiFiAttemptMs = now;
      Serial.println("Retrying Wi-Fi connection...");
      WiFi.disconnect();
      WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
    }
  }
}

void setup() {
  Serial.begin(115200);

  loadSettings();

  Wire.begin(SDA_PIN, SCL_PIN);
  oled.begin();

  pinMode(UP_BUTTON_PIN, INPUT_PULLUP);
  pinMode(DOWN_BUTTON_PIN, INPUT_PULLUP);

  uint32_t now = millis();
  upButton.changedAt = now;
  downButton.changedAt = now;

  for (uint8_t i = 0; i < NUM_FANS; i++) {
    bool pwmOK = ledcAttach(
        PWM_PINS[i], PWM_FREQUENCY, PWM_RESOLUTION);

    if (!pwmOK) {
      Serial.printf("PWM setup failed on GPIO %u\n", PWM_PINS[i]);
    }

    pinMode(TACH_PINS[i], INPUT);
    attachInterrupt(
        digitalPinToInterrupt(TACH_PINS[i]),
        tachISRs[i],
        RISING
    );

    writeFanDuty(i);
  }

  setupWebServerRoutes();

  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  lastWiFiAttemptMs = millis();

  Serial.print("Connecting to Wi-Fi: ");
  Serial.println(WIFI_SSID);

  lastSampleMs = millis();
  drawDisplay();
}

void loop() {
  uint32_t now = millis();

  updateButton(upButton, now);
  updateButton(downButton, now);

  bool upPressed = (upButton.stable == LOW);
  bool downPressed = (downButton.stable == LOW);
  bool bothPressed = upPressed && downPressed;

  if (bothPressed) {
    // Both buttons select the next fan and cancel any
    // pending single-button duty change.
    pendingButton = 0;

    if (!comboHandled) {
      selectedFan = (selectedFan + 1) % NUM_FANS;
      comboHandled = true;

      saveSettings();
      drawDisplay();
    }
  } else {
    comboHandled = false;

    if (upButton.pressedEvent && pendingButton == 0) {
      pendingButton = 1;
      pendingButtonAt = now;
    }

    if (downButton.pressedEvent && pendingButton == 0) {
      pendingButton = 2;
      pendingButtonAt = now;
    }

    // Apply an individual button action only after the chord
    // window has passed without the other button being pressed.
    if (pendingButton != 0 &&
        now - pendingButtonAt >= CHORD_WINDOW_MS) {
      if (pendingButton == 1) {
        increaseSelectedDuty();
      } else {
        decreaseSelectedDuty();
      }

      pendingButton = 0;
    }
  }

  updateRPM(now);
  serviceWiFiAndWebServer();

  static uint32_t lastDisplayMs = 0;
  if (now - lastDisplayMs >= 500) {
    lastDisplayMs = now;
    drawDisplay();
  }
}
