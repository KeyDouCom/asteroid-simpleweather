<p align="center">
  <img src="screenshots/icon.png" width="110" alt="SimpleWeather Icon"/>
</p>

<h1 align="center">SimpleWeather for AsteroidOS</h1>

<p align="center">
  Clean 5-page weather app for <strong>AsteroidOS 2.x</strong> smartwatches — current conditions, hourly forecast, 7-day outlook, and detailed metrics with zero API keys. Works over Watch Wi-Fi or automatically via the <a href="https://github.com/KeyDouCom/AsteroidSyncPlus">AsteroidSync+</a> BLE Bridge.
</p>

<p align="center">
  <img src="screenshots/main.png" width="180" alt="Current Weather"/>
  &nbsp;
  <img src="screenshots/hourly.png" width="180" alt="Hourly Forecast"/>
  &nbsp;
  <img src="screenshots/7day.png" width="180" alt="7-Day Forecast"/>
  <br/><br/>
  <img src="screenshots/details.png" width="180" alt="Weather Details"/>
  &nbsp;
  <img src="screenshots/settings.png" width="180" alt="Settings"/>
</p>

---

## Features
- **Current Weather:** Crisp watch-scale weather icons, temperature, high/low, rain chance, and wind speed.
- **Hourly & 7-Day Forecasts:** Swipe through the next 18 hours and full 7-day forecast with temperature range bars.
- **Details View:** Feels Like, Humidity, Wind speed & direction, UV Index, Sunrise, and Sunset.
- **Easy Location & Units:** 1-tap **Auto-Locate** or **Search City** (with built-in watch keyboard), plus `°C / °F` and `mph / km/h` toggles.
- **Wi-Fi + BLE Bridge Ready:** Uses direct Watch Wi-Fi when connected, and seamlessly falls back to the **AsteroidSync+ BLE HTTP Proxy** (`127.0.0.1:8765`) when Wi-Fi is off.
- **Offline Cache:** Caches your last forecast locally so you can still check the weather when offline.

---

## Install

### Option 1 — AsteroidSync+ Watch Store *(Recommended)*
Open **AsteroidSync+ → Watch Store → Apps → Daily → SimpleWeather** and tap **Install** (works over USB cable or Wi-Fi).

### Option 2 — Manual Install (ARMv7 AsteroidOS 2.x)
Download `asteroid-simpleweather-armv7.tar.gz` from [Releases](https://github.com/KeyDouCom/asteroid-simpleweather/releases) and extract onto your watch:
```bash
tar -xzf asteroid-simpleweather-armv7.tar.gz
cp asteroid-simpleweather /usr/bin/asteroid-simpleweather
chmod 755 /usr/bin/asteroid-simpleweather
cp asteroid-simpleweather.desktop /usr/share/applications/asteroid-simpleweather.desktop
```

---

## Building from Source
Requires the **AsteroidOS 2.x cross-compilation SDK** (`qml-asteroid` + `libcurl`):
```bash
source /path/to/asteroidos-sdk/environment-setup-armv7vehf-neon-oe-linux-gnueabi
mkdir build && cd build
cmake .. && make -j$(nproc)
```

---

## Credits
- Weather & geocoding data provided by [Open-Meteo](https://open-meteo.com/) (free, open-source, no API key required).
- Auto-locate IP geolocation powered by [ipwho.is](https://ipwho.is/).

---

## License
Released under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).
