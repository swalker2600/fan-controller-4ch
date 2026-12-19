#pragma once

#include <Arduino.h> // PROGMEM; needed because clang-format sorts this header ahead of Arduino.h

// Web page served from flash. The fan cards are built from the
// /status reply, so the same page works for any number of fans.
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
    const fans = [];      // {card, slider, rpm, duty} per fan
    let activeSlider = -1;

    function addFanCard(i, step) {
      const card = document.createElement('section');
      card.className = 'card';
      card.innerHTML =
        '<h2>Fan ' + (i + 1) + ' <span class="selected-label"></span></h2>' +
        '<div class="reading">Speed: <span class="rpm">--</span> RPM</div>' +
        '<div class="reading">Duty: <span class="duty">--</span></div>' +
        '<input type="range" min="0" max="100" step="' + step + '" value="50" ' +
        'aria-label="Fan ' + (i + 1) + ' duty cycle">' +
        '<div class="hint">Drag to set 0–100%</div>';
      fanContainer.appendChild(card);

      const fan = {
        card: card,
        slider: card.querySelector('input'),
        rpm: card.querySelector('.rpm'),
        duty: card.querySelector('.duty'),
        label: card.querySelector('.selected-label')
      };

      fan.slider.addEventListener('input', () => {
        activeSlider = i;
        fan.duty.textContent = fan.slider.value + '%';
        messageLabel.textContent = 'Release the slider to apply the setting.';
      });

      fan.slider.addEventListener('change', async () => {
        messageLabel.textContent = 'Applying Fan ' + (i + 1) + ' setting…';
        try {
          const response = await fetch(
            '/set?fan=' + i + '&duty=' + Number(fan.slider.value),
            { method: 'POST', cache: 'no-store' });
          if (!response.ok) {
            throw new Error('controller returned HTTP ' + response.status);
          }
          messageLabel.textContent = 'Fan ' + (i + 1) + ' updated.';
        } catch (error) {
          messageLabel.textContent = 'Could not apply setting: ' + error.message;
        }
        activeSlider = -1;
        refreshStatus();
      });

      fans.push(fan);
    }

    function fmtUp(s){const d=Math.floor(s/86400),hh=Math.floor(s%86400/3600),m=Math.floor(s%3600/60);return (d?d+'d ':'')+hh+'h '+m+'m';}

    async function refreshStatus() {
      try {
        const response = await fetch('/status', { cache: 'no-store' });
        if (!response.ok) throw new Error('HTTP ' + response.status);
        const data = await response.json();

        networkLabel.textContent = 'Connected — ' + data.ip +
          (data.health ? (h => ' · ' + `up ${fmtUp(h.uptime_s)} · RAM free ${(h.heap_free/1024).toFixed(1)} KB (min ${(h.heap_min/1024).toFixed(1)}, largest block ${(h.heap_largest/1024).toFixed(1)})`+(h.cpu_temp_c!=null?` · board ${h.cpu_temp_c.toFixed(1)} \u00b0C`:'')+` · last reset: ${h.reset_reason}`)(data.health) : '');

        while (fans.length < data.fans.length) {
          addFanCard(fans.length, data.step);
        }

        data.fans.forEach((reading, i) => {
          const fan = fans[i];
          const selected = (i === data.selected);
          fan.rpm.textContent = reading.rpm;
          fan.card.classList.toggle('selected', selected);
          fan.label.textContent = selected ? ' SELECTED' : '';

          // Don't overwrite the slider while the user is dragging it.
          if (activeSlider !== i) {
            fan.slider.value = reading.duty;
            fan.duty.textContent = reading.duty + '%';
          }
        });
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
