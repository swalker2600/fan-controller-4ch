/*
  4-channel 4-wire PWM fan controller
  ESP32-S3 DevKit

  copyright 2026 by steve walker
  released under the GNU GPL v3

  Controls the speed of four standard 4-wire PC fans with the two case
  buttons or from a web page over Wi-Fi. Shows each fan's duty cycle
  (PWM %) and measured speed (RPM) on the OLED and on the web page.
  Settings are saved to flash and restored after a power loss.

  There is also a 2-channel version for the ESP8266 Wemos D1 mini:
  https://github.com/swalker2600/fan-controller-2ch

  Buttons
    UP          raise the selected fan by 5%
    DOWN        lower the selected fan by 5%
    UP + DOWN   select the next fan

  Web interface
    GET  /                       control page
    GET  /status                 JSON: ip, selected fan, rpm and duty per fan
    POST /set?fan=N&duty=D       set fan N (0-based) to D% (0-100, 5% steps)

  Needs the ESP32 Arduino core 3.x (for ledcAttach) and the U8g2 library.

  Updates over Wi-Fi: define OTA_PASSWORD in secrets.h, upload once over
  USB, then pick the "fan-controller" network port in the Arduino IDE.

  See README.md for the parts list and wiring diagram.
*/

#include "health.h"
#include "webpage.h"
#include <Arduino.h>
#include <ArduinoOTA.h>
#include <Preferences.h>
#include <U8g2lib.h>
#include <WebServer.h>
#include <WiFi.h>
#include <Wire.h>

// ---------------------------------------------------------------
// User settings
// ---------------------------------------------------------------

// Wi-Fi network: WIFI_SSID and WIFI_PASSWORD live in secrets.h, which git
// ignores. Copy secrets.h.example to secrets.h and fill them in.
#include "secrets.h"

// Name of the network port in the Arduino IDE, also http://fan-controller.local
// when updates over Wi-Fi are on.
const char *HOSTNAME = "fan-controller";

// Static IP. Set USE_STATIC_IP to 0 for DHCP.
#define USE_STATIC_IP 1
IPAddress STATIC_IP( 192, 168, 8, 53 );
IPAddress STATIC_GATEWAY( 192, 168, 8, 1 );
IPAddress STATIC_SUBNET( 255, 255, 255, 0 );
IPAddress STATIC_DNS( 192, 168, 8, 1 );

constexpr uint8_t NUM_FANS = 4;

// ESP32-S3 DevKit GPIO numbers
constexpr uint8_t SDA_PIN = 8;
constexpr uint8_t SCL_PIN = 9;
const uint8_t PWM_PINS[NUM_FANS] = { 4, 5, 6, 7 };
const uint8_t TACH_PINS[NUM_FANS] = { 12, 13, 17, 10 };
constexpr uint8_t UP_BUTTON_PIN = 1;
constexpr uint8_t DOWN_BUTTON_PIN = 2;

// Tach pulses per revolution. Most PC fans give 2.
const uint8_t PULSES_PER_REV[NUM_FANS] = { 2, 2, 2, 2 };

// 1.3" 128x64 SH1106 OLED. Change the constructor for another display,
// for example U8G2_SSD1306_128X64_NONAME_F_HW_I2C.
U8G2_SH1106_128X64_NONAME_F_HW_I2C oled( U8G2_R0, U8X8_PIN_NONE );

// ---------------------------------------------------------------
// Constants
// ---------------------------------------------------------------

constexpr uint32_t PWM_FREQUENCY = 25000; // 4-wire fan spec: 25 kHz
constexpr uint8_t PWM_RESOLUTION = 8;
constexpr uint32_t PWM_MAX = ( 1UL << PWM_RESOLUTION ) - 1;
constexpr uint32_t RPM_SAMPLE_MS = 1000;
constexpr uint8_t DUTY_STEP = 5;
constexpr uint8_t DEFAULT_DUTY = 50;
constexpr uint32_t DEBOUNCE_MS = 30;
constexpr uint32_t CHORD_WINDOW_MS = 100; // wait this long for a two-button press
constexpr uint32_t DISPLAY_MS = 500;
constexpr uint32_t WIFI_RETRY_MS = 10000;
constexpr char PREF_NAMESPACE[] = "fancontrol";

// ---------------------------------------------------------------
// State
// ---------------------------------------------------------------

WebServer server( 80 );
Preferences preferences;

uint8_t dutyPercent[NUM_FANS];
volatile uint32_t tachPulses[NUM_FANS];
uint32_t measuredRPM[NUM_FANS];

uint8_t selectedFan = 0;
uint32_t lastSampleMs = 0;
uint32_t lastWiFiAttemptMs = 0;
bool httpServerStarted = false;

struct Button {
    uint8_t pin;
    bool lastRaw;
    bool stable;
    bool pressedEvent;
    uint32_t changedAt;
};

Button upButton = { UP_BUTTON_PIN, HIGH, HIGH, false, 0 };
Button downButton = { DOWN_BUTTON_PIN, HIGH, HIGH, false, 0 };

// A single button press waits CHORD_WINDOW_MS in case both are pressed.
enum PendingButton : uint8_t { PENDING_NONE, PENDING_UP, PENDING_DOWN };
PendingButton pendingButton = PENDING_NONE;
uint32_t pendingButtonAt = 0;
bool comboHandled = false;

// ---------------------------------------------------------------
// Tach interrupts
// ---------------------------------------------------------------

void ARDUINO_ISR_ATTR tach0ISR() { tachPulses[0] = tachPulses[0] + 1; }
void ARDUINO_ISR_ATTR tach1ISR() { tachPulses[1] = tachPulses[1] + 1; }
void ARDUINO_ISR_ATTR tach2ISR() { tachPulses[2] = tachPulses[2] + 1; }
void ARDUINO_ISR_ATTR tach3ISR() { tachPulses[3] = tachPulses[3] + 1; }

void ( *const tachISRs[NUM_FANS] )() = { tach0ISR, tach1ISR, tach2ISR, tach3ISR };

// ---------------------------------------------------------------
// Settings
// ---------------------------------------------------------------

void loadSettings() {
    for( uint8_t i = 0; i < NUM_FANS; i++ ) {
        dutyPercent[i] = DEFAULT_DUTY;
    }

    if( !preferences.begin( PREF_NAMESPACE, true ) ) {
        Serial.println( "Could not open saved settings; using defaults." );
        return;
    }

    uint8_t savedDuty[NUM_FANS];
    if( preferences.getBytesLength( "duty" ) == sizeof( savedDuty ) && preferences.getBytes( "duty", savedDuty, sizeof( savedDuty ) ) == sizeof( savedDuty ) ) {
        for( uint8_t i = 0; i < NUM_FANS; i++ ) {
            if( savedDuty[i] <= 100 && savedDuty[i] % DUTY_STEP == 0 ) {
                dutyPercent[i] = savedDuty[i];
            }
        }
    }

    uint8_t savedSelection = preferences.getUChar( "selected", 0 );
    if( savedSelection < NUM_FANS ) {
        selectedFan = savedSelection;
    }

    preferences.end();
}

void saveSettings() {
    if( !preferences.begin( PREF_NAMESPACE, false ) ) {
        Serial.println( "Could not open settings for saving." );
        return;
    }

    size_t dutyBytes = preferences.putBytes( "duty", dutyPercent, sizeof( dutyPercent ) );
    size_t selectionBytes = preferences.putUChar( "selected", selectedFan );

    if( dutyBytes != sizeof( dutyPercent ) || selectionBytes != 1 ) {
        Serial.println( "Could not save all settings." );
    }

    preferences.end();
}

// ---------------------------------------------------------------
// Fans
// ---------------------------------------------------------------

// The NPN transistor inverts the signal: GPIO HIGH pulls the fan's
// PWM wire LOW, so the GPIO duty is the inverse of the fan duty.
void writeFanDuty( uint8_t fan ) {
    uint32_t fanDuty = ( (uint32_t)dutyPercent[fan] * PWM_MAX + 50 ) / 100;
    ledcWrite( PWM_PINS[fan], PWM_MAX - fanDuty );
}

// Sets a fan's duty, then saves and redraws if anything changed.
void setFanDuty( uint8_t fan, uint8_t duty ) {
    if( duty > 100 ) {
        duty = 100;
    }
    if( duty == dutyPercent[fan] ) {
        return;
    }
    dutyPercent[fan] = duty;
    writeFanDuty( fan );
    saveSettings();
    drawDisplay();
}

void updateRPM( uint32_t now ) {
    uint32_t elapsedMs = now - lastSampleMs;
    if( elapsedMs < RPM_SAMPLE_MS ) {
        return;
    }
    lastSampleMs = now;

    uint32_t pulses[NUM_FANS];
    noInterrupts();
    for( uint8_t i = 0; i < NUM_FANS; i++ ) {
        pulses[i] = tachPulses[i];
        tachPulses[i] = 0;
    }
    interrupts();

    for( uint8_t i = 0; i < NUM_FANS; i++ ) {
        if( PULSES_PER_REV[i] > 0 ) {
            measuredRPM[i] = (uint32_t)( ( pulses[i] * 60000.0f ) / ( PULSES_PER_REV[i] * (float)elapsedMs ) );
        }
    }
}

// ---------------------------------------------------------------
// Display
// ---------------------------------------------------------------

// Header, one line per fan (">1 1410/ 40%", > marks the selected
// fan), and a footer with the button help.
void drawDisplay() {
    char line[24];

    oled.clearBuffer();
    oled.setFont( u8g2_font_5x7_tf );
    oled.drawStr( 0, 9, "FAN  RPM / DUTY" );

    for( uint8_t i = 0; i < NUM_FANS; i++ ) {
        snprintf( line, sizeof( line ), "%c%d %4lu/%3u%%", ( i == selectedFan ) ? '>' : ' ', i + 1, (unsigned long)measuredRPM[i], dutyPercent[i] );
        oled.drawStr( 0, 21 + i * 10, line );
    }

    oled.drawStr( 0, 63, "UP/DN: 5%  BOTH: NEXT" );
    oled.sendBuffer();
}

// ---------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------

void updateButton( Button &button, uint32_t now ) {
    button.pressedEvent = false;

    bool raw = digitalRead( button.pin );
    if( raw != button.lastRaw ) {
        button.lastRaw = raw;
        button.changedAt = now;
    }

    if( now - button.changedAt >= DEBOUNCE_MS && raw != button.stable ) {
        button.stable = raw;
        // INPUT_PULLUP: LOW means pressed.
        if( button.stable == LOW ) {
            button.pressedEvent = true;
        }
    }
}

void serviceButtons( uint32_t now ) {
    updateButton( upButton, now );
    updateButton( downButton, now );

    bool bothPressed = ( upButton.stable == LOW ) && ( downButton.stable == LOW );

    if( bothPressed ) {
        // Both buttons select the next fan and cancel any pending
        // single-button change.
        pendingButton = PENDING_NONE;
        if( !comboHandled ) {
            comboHandled = true;
            selectedFan = ( selectedFan + 1 ) % NUM_FANS;
            saveSettings();
            drawDisplay();
        }
        return;
    }

    comboHandled = false;

    if( pendingButton == PENDING_NONE ) {
        if( upButton.pressedEvent ) {
            pendingButton = PENDING_UP;
            pendingButtonAt = now;
        } else if( downButton.pressedEvent ) {
            pendingButton = PENDING_DOWN;
            pendingButtonAt = now;
        }
    }

    // Apply a single-button action once the chord window has passed
    // without the other button being pressed.
    if( pendingButton != PENDING_NONE && now - pendingButtonAt >= CHORD_WINDOW_MS ) {
        uint8_t duty = dutyPercent[selectedFan];
        if( pendingButton == PENDING_UP ) {
            setFanDuty( selectedFan, duty <= 100 - DUTY_STEP ? duty + DUTY_STEP : 100 );
        } else {
            setFanDuty( selectedFan, duty >= DUTY_STEP ? duty - DUTY_STEP : 0 );
        }
        pendingButton = PENDING_NONE;
    }
}

// ---------------------------------------------------------------
// Wi-Fi
// ---------------------------------------------------------------

// Applies the static IP (if enabled) and starts connecting.
void wifiBegin() {
#if USE_STATIC_IP
    if( !WiFi.config( STATIC_IP, STATIC_GATEWAY, STATIC_SUBNET, STATIC_DNS ) ) {
        Serial.println( "Static IP setup failed; using DHCP." );
    }
#endif
    WiFi.begin( WIFI_SSID, WIFI_PASSWORD );
}

// ---------------------------------------------------------------
// Updates over Wi-Fi
// ---------------------------------------------------------------

// Off unless secrets.h defines OTA_PASSWORD: without a password anyone on
// the network could replace the firmware. The update runs inside
// ArduinoOTA.handle(), so the buttons and web page don't answer until it's
// done. The fans keep their speed, and run at full speed for a moment while
// the board restarts. If the update fails, the old firmware keeps running.
#if defined( OTA_PASSWORD )
constexpr uint16_t OTA_PORT = 3232;
bool otaStarted = false;

void drawUpdate( const char *text ) {
    oled.clearBuffer();
    oled.setFont( u8g2_font_5x7_tf );
    oled.drawStr( 0, 35, text );
    oled.sendBuffer();
}

void otaBegin() {
    static_assert( sizeof( OTA_PASSWORD ) > 1, "OTA_PASSWORD in secrets.h is empty" );
    ArduinoOTA.setPort( OTA_PORT );
    ArduinoOTA.setHostname( HOSTNAME );
    ArduinoOTA.setPassword( OTA_PASSWORD );
    ArduinoOTA.onStart( []() {
        Serial.println( "Update started" );
        drawUpdate( "Updating..." );
    } );
    ArduinoOTA.onProgress( []( unsigned int done, unsigned int total ) {
        static uint8_t shown = 255;
        uint8_t pct = 0;
        if( total > 0 )
            pct = (uint8_t)( done * 100ULL / total );
        if( pct / 10 == shown / 10 )
            return; // drawing takes time, so only every 10 %
        shown = pct;
        char line[24];
        snprintf( line, sizeof( line ), "Updating... %u%%", pct );
        drawUpdate( line );
    } );
    ArduinoOTA.onEnd( []() {
        Serial.println( "Update done, restarting" );
        drawUpdate( "Update done, restarting" );
    } );
    ArduinoOTA.onError( []( ota_error_t e ) {
        if( e == OTA_AUTH_ERROR ) {
            Serial.println( "Update failed (wrong password)" );
        } else {
            Serial.printf( "Update failed (error %u)\n", (unsigned)e );
        }
    } );
    ArduinoOTA.begin(); // also starts mDNS
    otaStarted = true;
    Serial.println( "Updates over Wi-Fi are on" );
}
#endif

// ---------------------------------------------------------------
// Web server
// ---------------------------------------------------------------

bool parseUnsignedArgument( const String &text, int &value ) {
    if( text.length() == 0 || text.length() > 3 ) {
        return false;
    }
    for( size_t i = 0; i < text.length(); i++ ) {
        if( text[i] < '0' || text[i] > '9' ) {
            return false;
        }
    }
    value = text.toInt();
    return true;
}

void handleRoot() {
    server.sendHeader( "Cache-Control", "no-store" );
    server.send_P( 200, "text/html", INDEX_HTML );
}

void handleStatus() {
    String json;
    json.reserve( 64 + NUM_FANS * 32 );

    json = "{\"ip\":\"";
    json += WiFi.localIP().toString();
    json += "\",\"selected\":";
    json += selectedFan;
    json += ",\"step\":";
    json += DUTY_STEP;
    json += ",\"fans\":[";
    for( uint8_t i = 0; i < NUM_FANS; i++ ) {
        if( i > 0 ) {
            json += ',';
        }
        json += "{\"rpm\":";
        json += (unsigned long)measuredRPM[i];
        json += ",\"duty\":";
        json += dutyPercent[i];
        json += '}';
    }
    json += "],\"health\":";
    json += healthJson();
    json += '}';

    server.sendHeader( "Cache-Control", "no-store" );
    server.send( 200, "application/json", json );
}

void handleSet() {
    int fanIndex;
    int newDuty;

    if( !server.hasArg( "fan" ) || !server.hasArg( "duty" ) ) {
        server.send( 400, "text/plain", "Required: fan and duty" );
        return;
    }
    if( !parseUnsignedArgument( server.arg( "fan" ), fanIndex ) || !parseUnsignedArgument( server.arg( "duty" ), newDuty ) ) {
        server.send( 400, "text/plain", "fan and duty must be numbers" );
        return;
    }
    if( fanIndex >= NUM_FANS || newDuty > 100 || newDuty % DUTY_STEP != 0 ) {
        server.send( 400, "text/plain", "fan must be 0-" + String( NUM_FANS - 1 ) + "; duty must be 0-100 in " + String( DUTY_STEP ) + "% steps" );
        return;
    }

    if( selectedFan != fanIndex ) {
        selectedFan = fanIndex;
        saveSettings();
    }
    setFanDuty( fanIndex, newDuty );
    drawDisplay();

    server.send( 200, "text/plain", "OK" );
}

void handleNotFound() { server.send( 404, "text/plain", "Not found" ); }

void setupWebServerRoutes() {
    server.on( "/", HTTP_GET, handleRoot );
    server.on( "/status", HTTP_GET, handleStatus );
    server.on( "/set", HTTP_POST, handleSet );
    server.onNotFound( handleNotFound );
}

// Starts the web server once Wi-Fi is up, stops it when Wi-Fi drops,
// and retries the connection every WIFI_RETRY_MS.
void serviceWiFiAndWebServer( uint32_t now ) {
    if( WiFi.status() == WL_CONNECTED ) {
        if( !httpServerStarted ) {
            server.begin();
            httpServerStarted = true;
            Serial.print( "Web interface: http://" );
            Serial.println( WiFi.localIP() );
        }
        server.handleClient();
#if defined( OTA_PASSWORD )
        if( !otaStarted ) {
            otaBegin();
        }
        ArduinoOTA.handle();
#endif
        return;
    }

    if( httpServerStarted ) {
        server.stop();
        httpServerStarted = false;
        Serial.println( "Wi-Fi disconnected; web server stopped." );
    }

    if( now - lastWiFiAttemptMs >= WIFI_RETRY_MS ) {
        lastWiFiAttemptMs = now;
        Serial.println( "Retrying Wi-Fi connection..." );
        WiFi.disconnect();
        wifiBegin();
    }
}

// ---------------------------------------------------------------
// Setup and loop
// ---------------------------------------------------------------

void setup() {
    Serial.begin( 115200 );

    loadSettings();

    Wire.begin( SDA_PIN, SCL_PIN );
    oled.begin();

    pinMode( UP_BUTTON_PIN, INPUT_PULLUP );
    pinMode( DOWN_BUTTON_PIN, INPUT_PULLUP );

    for( uint8_t i = 0; i < NUM_FANS; i++ ) {
        if( !ledcAttach( PWM_PINS[i], PWM_FREQUENCY, PWM_RESOLUTION ) ) {
            Serial.printf( "PWM setup failed on GPIO %u\n", PWM_PINS[i] );
        }
        writeFanDuty( i );

        // The fan's tach output is open collector and needs a pull-up
        // to 3.3V (never 5V or 12V on the ESP32-S3).
        pinMode( TACH_PINS[i], INPUT );
        attachInterrupt( digitalPinToInterrupt( TACH_PINS[i] ), tachISRs[i], RISING );
    }

    setupWebServerRoutes();

    Serial.print( "Connecting to Wi-Fi: " );
    Serial.println( WIFI_SSID );
    WiFi.mode( WIFI_STA );
    // Keep the radio awake. With the ESP32's default modem sleep the router
    // holds packets for us until the next beacon (about 90-220 ms ping), and
    // the main controller's polls of /status time out now and then.
    WiFi.setSleep( false );
    WiFi.setAutoReconnect( true );
    wifiBegin();

    uint32_t now = millis();
    lastWiFiAttemptMs = now;
    lastSampleMs = now;
    upButton.changedAt = now;
    downButton.changedAt = now;

    drawDisplay();
}

void loop() {
    static uint32_t lastDisplayMs = 0;
    uint32_t now = millis();

    serviceButtons( now );
    updateRPM( now );
    serviceWiFiAndWebServer( now );

    if( now - lastDisplayMs >= DISPLAY_MS ) {
        lastDisplayMs = now;
        drawDisplay();
    }
}
