# 🌱 PlantCare — Smart Plant Monitoring System

A React + Node.js dashboard for monitoring and controlling an Arduino/ESP32-based plant watering system. View real-time sensor data, control your water pump, and configure automatic watering — all from any browser.

**Live Demo:** https://plantcare-monitoring.netlify.app

![PlantCare System](docs/images/plantcare-system.svg)

---

## Features

- **Live Dashboard** — Soil humidity, temperature, and air humidity updated every 10 seconds
- **Pump Control** — Start/stop the water pump manually or let the system handle it automatically
- **Auto Mode** — Watering triggers automatically when soil drops below your configured threshold
- **History Charts** — Interactive Chart.js graphs for the past hour up to a full week
- **Dark Mode** — Toggle light/dark theme, persisted across sessions
- **Responsive** — Works on desktop, tablet, and phone

---

## Tech Stack

| Layer | Technology |
|---|---|
| Frontend | React 19, Chart.js, FontAwesome, Axios |
| Backend | Node.js, Express 5, SQLite3, node-cron |
| Hardware | ESP32, DHT22, Capacitive Soil Sensor, Relay |
| Process Manager | PM2 |

---

## Quick Start

### Prerequisites
- Node.js 18+
- npm
- PM2 (`npm install -g pm2`)

### 1. Install
```bash
git clone <your-repo-url>
cd site_smp
npm install
```

### 2. Configure
```bash
cp .env.example .env
# Edit .env — set PORT, DATABASE_PATH, and CORS_ORIGIN
```

### 3. Run (Development)
```bash
npm run dev        # Starts both backend (5001) and frontend (3000) concurrently
```

### 4. Run (Production)
```bash
npm run build                  # Build the React frontend
pm2 start ecosystem.config.js  # Start the backend with PM2
pm2 save && pm2 startup        # Persist across reboots
```

The server serves the built frontend and API from a single port (`5001` by default).

---

## Environment Variables

| Variable | Default | Description |
|---|---|---|
| `NODE_ENV` | `production` | Environment mode |
| `PORT` | `5001` | Server port |
| `DATABASE_PATH` | `./server/database.sqlite` | SQLite file path |
| `CORS_ORIGIN` | `*` | Allowed frontend origins |

See `.env.example` for the full list including email alerts and hardware calibration.

---

## API Reference

| Method | Endpoint | Description |
|---|---|---|
| `POST` | `/api/data` | Receive sensor data from Arduino |
| `GET` | `/api/latest` | Latest reading + system status + settings |
| `GET` | `/api/history?hours=24` | Historical data for charts |
| `POST` | `/api/command` | Send pump on/off or mode command |
| `PUT` | `/api/settings` | Update watering threshold, mode, interval |
| `GET` | `/api/health` | Health check |

**POST /api/data payload:**
```json
{ "soil": 35.5, "temp": 22.1, "hum": 65.3, "pump": "off" }
```

---

## Arduino / ESP32 Setup

1. Open `arduino/SmartPlant_ESP32/SmartPlant_ESP32.ino` in Arduino IDE
2. Set your WiFi credentials and server IP:
   ```cpp
   const char* ssid = "YOUR_SSID";
   const char* password = "YOUR_PASSWORD";
   const char* serverURL = "http://192.168.1.100:5001";
   ```
3. Install libraries: `WiFi`, `HTTPClient`, `ArduinoJson`, `DHT sensor library`
4. Upload to your ESP32

**Pin mapping:**

| Sensor | ESP32 Pin |
|---|---|
| Soil Moisture (AOUT) | GPIO36 (A0) |
| DHT22 Data | GPIO4 |
| Relay IN | GPIO2 |
| Status LED | GPIO5 |

---

## Project Structure

```
site_smp/
├── src/
│   ├── App.js                  # Root component, data fetching, routing
│   ├── components/
│   │   ├── Dashboard.js        # Sensor cards + pump controls
│   │   ├── Chart.js            # Historical data charts
│   │   ├── Settings.js         # Config form + Arduino docs
│   │   └── PlantCareIcon.js    # SVG logo component
│   └── App.css                 # All styles + CSS variables + dark mode
├── server/
│   └── server.js               # Express API + SQLite + cron jobs
├── arduino/
│   └── SmartPlant_ESP32.ino    # Firmware for ESP32
├── docs/
│   ├── DEPLOYMENT.md           # Raspberry Pi / Linux production guide
│   └── HARDWARE_SETUP.md       # Wiring diagrams and component specs
├── ecosystem.config.js         # PM2 process config
└── .env.example                # Environment variable template
```

---

## Hardware Wiring Summary

```
ESP32 ──── Soil Sensor (AOUT → GPIO36)
      ──── DHT22       (DATA → GPIO4)
      ──── Relay       (IN   → GPIO2) ──── Water Pump
      ──── Status LED  (     → GPIO5)
```

Full wiring diagram and component specs in [`docs/HARDWARE_SETUP.md`](docs/HARDWARE_SETUP.md).

---

## Deployment

For a full production deployment on a Raspberry Pi or Linux server, see [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md). It covers static IP setup, firewall config, PM2 auto-start, database backups, and cron jobs.

---

## License

MIT
