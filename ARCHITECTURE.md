# 🔌 PlantCare — System Architecture & Connections

## System Overview

PlantCare is a three-tier IoT system: physical hardware (ESP32 + sensors) → a Node.js/Express backend with SQLite → a React frontend dashboard. The hardware pushes data; the frontend pulls it. Commands flow in reverse: browser → server (state change) → ESP32 (polls and reacts).

```
┌─────────────────────────────────────────────────────────────────────┐
│                         BROWSER (React)                             │
│  Dashboard  │  History Charts  │  Settings                          │
│      ↕ HTTP/Axios (polling every 10s)                               │
├─────────────────────────────────────────────────────────────────────┤
│                    NODE.JS / EXPRESS SERVER :5001                   │
│  REST API  │  SQLite3 DB  │  node-cron scheduler  │  Static serve   │
│      ↕ HTTP/JSON (polling every 30s)                                │
├─────────────────────────────────────────────────────────────────────┤
│                        ESP32 HARDWARE                               │
│  DHT22  │  Soil Sensor  │  Relay → Pump  │  Status LED             │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 1. Hardware Layer

### Components & Pins

```
ESP32 DevKit V1
│
├── GPIO36 (A0) ←── Capacitive Soil Moisture Sensor (AOUT)
│                   VCC → 5V, GND → GND
│
├── GPIO4  ←────── DHT22 Temperature & Humidity (DATA)
│                   VCC → 3.3V, GND → GND
│
├── GPIO2  ─────→  Relay Module (IN)
│                   VCC → 5V, GND → GND
│                   NO terminal → Water Pump (+)
│                   COM terminal → 12V PSU (+)
│
├── GPIO5  ─────→  Status LED (via 220Ω resistor → GND)
│
├── 5V     ─────→  Soil Sensor VCC, Relay VCC
├── 3.3V   ─────→  DHT22 VCC
└── GND    ─────→  All component GNDs
```

### Sensor Calibration

| Sensor | Dry Value | Wet Value | Output |
|---|---|---|---|
| Soil Moisture | 4095 (ADC raw) | 1500 (ADC raw) | 0–100% mapped |
| DHT22 Temp | — | — | °C float |
| DHT22 Humidity | — | — | % float |

---

## 2. Firmware → Server Communication

The ESP32 runs three timed loops:

| Task | Interval | Action |
|---|---|---|
| Read sensors | 5 seconds | Updates local variables |
| Send data | 30 seconds | `POST /api/data` |
| Poll commands | 10 seconds | `GET /api/latest` → act on pump/mode |

### Data Flow: ESP32 → Server

```
ESP32 reads sensors
    │
    ▼
POST http://<server>:5001/api/data
Body: { "soil": 45.2, "temp": 23.1, "hum": 67.8, "pump": "off" }
    │
    ▼
Server validates fields → inserts into sensor_data table
Updates systemStatus.lastHeartbeat
Returns: { "success": true, "id": 42 }
```

### Command Flow: Server → ESP32

```
ESP32 polls GET /api/latest every 10s
    │
    ▼
Server returns:
  {
    sensorData: { ... },
    systemStatus: { pumpStatus, currentMode },
    settings: { humidity_threshold, watering_mode, scheduled_interval }
  }
    │
    ▼
ESP32 checks:
  • If pumpStatus changed → start/stop relay (GPIO2)
  • If mode == "auto" && soil < threshold → startPump()
  • If soil > threshold + 15 && pump on → stopPump()
  • Safety: auto-stop pump after 30s max runtime
```

---

## 3. Server Layer

### Express API Endpoints

| Method | Route | Handler | DB Operation |
|---|---|---|---|
| POST | `/api/data` | Receive Arduino payload | INSERT sensor_data |
| GET | `/api/latest` | Dashboard polling | SELECT latest row + settings |
| GET | `/api/history` | Chart data | SELECT rows by time range |
| POST | `/api/command` | Pump/mode command | Update systemStatus (in-memory) |
| PUT | `/api/settings` | Save settings | UPDATE settings table |
| GET | `/api/health` | Health check | — |

### Database Schema

```sql
-- Sensor readings (append-only)
CREATE TABLE sensor_data (
  id             INTEGER PRIMARY KEY AUTOINCREMENT,
  soil_humidity  REAL    NOT NULL,
  temperature    REAL    NOT NULL,
  air_humidity   REAL    NOT NULL,
  pump_status    TEXT    NOT NULL,
  timestamp      DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- System configuration (single row, updated in place)
CREATE TABLE settings (
  id                  INTEGER PRIMARY KEY AUTOINCREMENT,
  humidity_threshold  INTEGER DEFAULT 30,
  watering_mode       TEXT    DEFAULT 'auto',
  scheduled_interval  INTEGER DEFAULT 12,
  last_updated        DATETIME DEFAULT CURRENT_TIMESTAMP
);
```

### In-Memory State

The server holds a `systemStatus` object in RAM (not persisted) that tracks:
```js
{
  isOnline: bool,        // true if heartbeat < 5 min ago
  lastHeartbeat: Date,   // updated on every POST /api/data
  pumpStatus: 'on'|'off',
  currentMode: 'auto'|'manual'
}
```

> ⚠️ This resets on server restart. The pump command sent via the dashboard changes this in-memory state; the ESP32 then picks it up on its next poll.

### Scheduled Jobs (node-cron)

| Schedule | Job |
|---|---|
| Every hour (`0 * * * *`) | Auto-watering check: reads latest soil + threshold, triggers pump if needed |
| Every 60s (setInterval) | Marks system offline if no heartbeat in 5 minutes |

---

## 4. Frontend Layer

### Component Tree

```
App.js
├── State: sensorData, systemStatus, settings, currentView, darkMode
├── Effect: fetchLatestData() every 10s → GET /api/latest
│
├── <Header>  — nav tabs, online/offline badge, dark mode toggle
│
├── <Dashboard>           (currentView === 'dashboard')
│   ├── Mode Card         — Auto/Manual toggle → POST /api/command
│   ├── Pump Card         — Start/Stop → POST /api/command
│   ├── Soil Sensor Card  — color-coded by threshold
│   ├── Temp Sensor Card
│   ├── Air Humidity Card
│   └── System Info Cards — last update, health, auto mode info
│
├── <Chart>               (currentView === 'chart')
│   ├── Time range selector — triggers GET /api/history?hours=N
│   ├── Line chart (Chart.js) — soil, temp, air humidity
│   └── Summary stats — min/avg/max per metric
│
└── <Settings>            (currentView === 'settings')
    ├── Humidity threshold slider → PUT /api/settings
    ├── Mode radio buttons        → PUT /api/settings
    ├── Schedule interval select  → PUT /api/settings
    └── Arduino API reference panel
```

### API Base URL Strategy

```js
// src/App.js
const API_BASE_URL = process.env.NODE_ENV === 'production'
  ? ''                           // Same origin — served from Express
  : 'http://172.20.10.2:5001';  // Local dev IP
```

In production, React is built and served as static files from Express, so all API calls use relative URLs (same origin, no CORS needed).

---

## 5. Data Flow Diagrams

### Normal Operation (Auto Mode)

```
[Every 30s]  ESP32 ──POST /api/data──► Server ──INSERT──► SQLite

[Every 10s]  Browser ──GET /api/latest──► Server ──SELECT──► SQLite
                                              │
                                         Returns: sensorData
                                                  systemStatus
                                                  settings
                                              │
                                         React re-renders cards

[Every 10s]  ESP32 ──GET /api/latest──► Server
                                              │
                                         soil < threshold?
                                              │ YES
                                         systemStatus.pumpStatus = 'on'
                                              │
                                         ESP32 → GPIO2 HIGH → Relay → Pump ON
```

### Manual Pump Control

```
User clicks "Start" in browser
    │
    ▼
POST /api/command  { "pump": "on" }
    │
    ▼
Server: systemStatus.pumpStatus = 'on'
    │
    ▼
ESP32 next poll (≤10s): sees pumpStatus changed → GPIO2 HIGH → Pump ON
    │
    ▼
ESP32 next POST /api/data: includes "pump": "on"
    │
    ▼
Browser refreshes (≤10s): shows pump ON state
```

---

## 6. Network Configuration

### Development

```
Mac (browser)    :3000  ←→  React dev server (npm start)
Mac (backend)    :5001  ←→  Express + SQLite
ESP32            :5001  ←→  WiFi → same LAN → Mac IP
```

### Production (Raspberry Pi / Linux)

```
Internet / LAN
    │
    ▼
:5001 (Express)
    ├── GET /*       → serves React build/
    └── /api/*       → API handlers → SQLite
         ↑
      ESP32 (same LAN) polls every 10–30s
```

### Required Firewall Rules

| Port | Protocol | Direction | Purpose |
|---|---|---|---|
| 5001 | TCP | Inbound | API + dashboard access |
| 22 | TCP | Inbound | SSH management |

---

## 7. Key Design Decisions

| Decision | Rationale |
|---|---|
| Polling (not WebSockets) | Simpler firmware; ESP32 can't maintain persistent connections reliably |
| SQLite (not Postgres) | Single-file DB, zero config, sufficient for ~1 reading/30s at home scale |
| In-memory systemStatus | Commands need sub-10s response; DB writes would add latency |
| React served from Express | Single port in production; avoids CORS entirely |
| PM2 process manager | Auto-restart on crash, log rotation, startup on boot |

---

## 8. Netlify Deployment Notes

Netlify hosts **static files only** — it cannot run the Express backend or SQLite. Options:

| Part | Where to host |
|---|---|
| React frontend | **Netlify** (static build) |
| Express API + SQLite | Separate server (Raspberry Pi, Railway, Fly.io, Render) |

For Netlify frontend-only deployment, set the API URL in the build:
```
REACT_APP_API_URL=https://your-backend-host.com
```
And update `App.js` to use `process.env.REACT_APP_API_URL` as the base URL.

A `netlify.toml` is required for React Router compatibility:
```toml
[build]
  command = "npm run build"
  publish = "build"

[[redirects]]
  from = "/*"
  to = "/index.html"
  status = 200
```
