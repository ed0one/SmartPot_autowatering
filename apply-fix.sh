#!/bin/bash
# Run this from your site_smp project root: bash apply-fix.sh

set -e
echo "🔧 Applying PlantCare null-safety fixes..."

# ── App.js ────────────────────────────────────────────────────────────────────
cat > src/App.js << 'APPEOF'
import React, { useState, useEffect } from "react";
import axios from "axios";
import { FontAwesomeIcon } from "@fortawesome/react-fontawesome";
import { faCog, faMoon, faSun } from "@fortawesome/free-solid-svg-icons";
import PlantCareIcon from "./components/PlantCareIcon";
import Dashboard from "./components/Dashboard";
import Settings from "./components/Settings";
import Chart from "./components/Chart";
import "./App.css";

const API_BASE_URL =
  process.env.REACT_APP_API_URL ||
  (process.env.NODE_ENV === "production" ? "" : "http://172.20.10.2:5001");

const DEFAULT_STATUS = { isOnline: false, pumpStatus: "off", currentMode: "auto" };
const DEFAULT_SETTINGS = { humidity_threshold: 30, watering_mode: "auto", scheduled_interval: 12 };

function App() {
  const [currentView, setCurrentView] = useState("dashboard");
  const [darkMode, setDarkMode] = useState(false);
  const [sensorData, setSensorData] = useState(null);
  const [systemStatus, setSystemStatus] = useState(DEFAULT_STATUS);
  const [settings, setSettings] = useState(DEFAULT_SETTINGS);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  const fetchLatestData = async () => {
    try {
      const response = await axios.get(`${API_BASE_URL}/api/latest`, { timeout: 8000 });
      const data = response.data;
      setSensorData(data.sensorData ?? null);
      // Never allow systemStatus or settings to become null/undefined
      setSystemStatus(
        data.systemStatus && typeof data.systemStatus === "object"
          ? { ...DEFAULT_STATUS, ...data.systemStatus }
          : DEFAULT_STATUS
      );
      setSettings(
        data.settings && typeof data.settings === "object"
          ? { ...DEFAULT_SETTINGS, ...data.settings }
          : DEFAULT_SETTINGS
      );
      setError(null);
    } catch (err) {
      setError("No backend connected — running in offline mode");
      console.error("API Error:", err);
    } finally {
      setLoading(false);
    }
  };

  const sendPumpCommand = async (command) => {
    try {
      await axios.post(`${API_BASE_URL}/api/command`, { pump: command });
      await fetchLatestData();
    } catch (err) {
      setError("Failed to send pump command");
    }
  };

  const changeWateringMode = async (mode) => {
    try {
      await axios.post(`${API_BASE_URL}/api/command`, { mode });
      await axios.put(`${API_BASE_URL}/api/settings`, { watering_mode: mode });
      await fetchLatestData();
    } catch (err) {
      setError("Failed to change watering mode");
    }
  };

  const updateSettings = async (newSettings) => {
    try {
      await axios.put(`${API_BASE_URL}/api/settings`, newSettings);
      await fetchLatestData();
    } catch (err) {
      setError("Failed to update settings");
      throw err;
    }
  };

  const formatTimestamp = (timestamp) => {
    if (!timestamp) return "Never";
    return new Date(timestamp).toLocaleString();
  };

  useEffect(() => {
    fetchLatestData();
    const interval = setInterval(fetchLatestData, 10000);
    return () => clearInterval(interval);
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    document.body.classList.toggle("dark-mode", darkMode);
  }, [darkMode]);

  if (loading) {
    return (
      <div className="app loading">
        <div className="loading-spinner">
          <PlantCareIcon size="48" className="spin" />
          <p>Loading PlantCare System...</p>
        </div>
      </div>
    );
  }

  return (
    <div className={`app ${darkMode ? "dark-mode" : ""}`}>
      <header className="app-header">
        <div className="header-left">
          <div className="logo">
            <PlantCareIcon size="32" />
            <h1>PlantCare</h1>
          </div>
        </div>

        <div className="header-center">
          <nav className="nav-tabs">
            <button className={currentView === "dashboard" ? "active" : ""} onClick={() => setCurrentView("dashboard")}>Dashboard</button>
            <button className={currentView === "chart" ? "active" : ""} onClick={() => setCurrentView("chart")}>History</button>
            <button className={currentView === "settings" ? "active" : ""} onClick={() => setCurrentView("settings")}>
              <FontAwesomeIcon icon={faCog} /> Settings
            </button>
          </nav>
        </div>

        <div className="header-right">
          <div className="system-status">
            <span className={`status-indicator ${systemStatus.isOnline ? "online" : "offline"}`}>
              {systemStatus.isOnline ? "ONLINE" : "OFFLINE"}
            </span>
          </div>
          <button className="dark-mode-toggle" onClick={() => setDarkMode(d => !d)}>
            <FontAwesomeIcon icon={darkMode ? faSun : faMoon} />
          </button>
        </div>
      </header>

      {error && (
        <div className="error-banner">
          <p>{error}</p>
          <button onClick={() => setError(null)}>×</button>
        </div>
      )}

      <main className="app-main">
        {currentView === "dashboard" && (
          <Dashboard
            sensorData={sensorData}
            systemStatus={systemStatus}
            settings={settings}
            onPumpCommand={sendPumpCommand}
            onModeChange={changeWateringMode}
            formatTimestamp={formatTimestamp}
          />
        )}
        {currentView === "chart" && <Chart apiBaseUrl={API_BASE_URL} />}
        {currentView === "settings" && <Settings settings={settings} onUpdateSettings={updateSettings} />}
      </main>

      <footer className="app-footer">
        <p>PlantCare Monitoring System - Smart Plant Care Made Simple</p>
      </footer>
    </div>
  );
}

export default App;
APPEOF

# ── Dashboard.js ──────────────────────────────────────────────────────────────
cat > src/components/Dashboard.js << 'DASHEOF'
import React from "react";
import { FontAwesomeIcon } from "@fortawesome/react-fontawesome";
import {
  faTint,
  faThermometerHalf,
  faWater,
  faPlay,
  faStop,
  faClock,
  faExclamationTriangle,
} from "@fortawesome/free-solid-svg-icons";

function Dashboard({
  sensorData,
  systemStatus,
  settings,
  onPumpCommand,
  onModeChange,
  formatTimestamp,
}) {
  // Destructure with ?? fallbacks — guards against any null that slips through
  const isOnline    = systemStatus?.isOnline    ?? false;
  const pumpStatus  = systemStatus?.pumpStatus  ?? "off";
  const currentMode = systemStatus?.currentMode ?? "auto";
  const threshold   = settings?.humidity_threshold ?? 30;

  const getSoilStatus = (v) => {
    if (v == null) return "unknown";
    if (v < threshold) return "critical";
    if (v < threshold + 10) return "warning";
    return "good";
  };

  const getTempStatus = (t) => {
    if (t == null) return "unknown";
    return t < 15 || t > 35 ? "warning" : "good";
  };

  const getAirStatus = (h) => {
    if (h == null) return "unknown";
    return h < 30 || h > 80 ? "warning" : "good";
  };

  return (
    <div className="dashboard">
      <div className="status-cards">
        <div className="status-card mode-card">
          <div className="card-header">
            <h3>Watering Mode</h3>
          </div>
          <div className="card-body">
            <div className="mode-display">
              <span className={`mode-badge ${currentMode}`}>
                {currentMode.toUpperCase()}
              </span>
            </div>
            <div className="mode-controls">
              <button
                className={`mode-btn ${currentMode === "auto" ? "active" : ""}`}
                onClick={() => onModeChange("auto")}
              >
                Auto
              </button>
              <button
                className={`mode-btn ${currentMode === "manual" ? "active" : ""}`}
                onClick={() => onModeChange("manual")}
              >
                Manual
              </button>
            </div>
          </div>
        </div>

        <div className="status-card pump-card">
          <div className="card-header">
            <h3>Water Pump</h3>
          </div>
          <div className="card-body">
            <div className="pump-status">
              <FontAwesomeIcon
                icon={faWater}
                className={`pump-icon ${pumpStatus === "on" ? "active" : ""}`}
              />
              <span className={`pump-status-text ${pumpStatus}`}>
                {pumpStatus.toUpperCase()}
              </span>
            </div>
            <div className="pump-controls">
              <button
                className={`pump-btn start ${pumpStatus === "on" ? "active" : ""}`}
                onClick={() => onPumpCommand("on")}
                disabled={currentMode === "auto"}
              >
                <FontAwesomeIcon icon={faPlay} /> Start
              </button>
              <button
                className={`pump-btn stop ${pumpStatus === "off" ? "active" : ""}`}
                onClick={() => onPumpCommand("off")}
              >
                <FontAwesomeIcon icon={faStop} /> Stop
              </button>
            </div>
            {currentMode === "auto" && (
              <p className="pump-note">Manual control disabled in auto mode</p>
            )}
          </div>
        </div>
      </div>

      <div className="sensor-cards">
        <div className={`sensor-card soil-humidity ${getSoilStatus(sensorData?.soil_humidity)}`}>
          <div className="card-header">
            <FontAwesomeIcon icon={faTint} />
            <h3>Soil Humidity</h3>
          </div>
          <div className="card-body">
            <div className="sensor-value">
              <span className="value">
                {sensorData?.soil_humidity != null ? sensorData.soil_humidity.toFixed(1) : "--"}
              </span>
              <span className="unit">%</span>
            </div>
            <div className="sensor-info">
              <p>Threshold: {threshold}%</p>
              {sensorData?.soil_humidity != null && sensorData.soil_humidity < threshold && (
                <div className="alert">
                  <FontAwesomeIcon icon={faExclamationTriangle} />
                  <span>Needs watering</span>
                </div>
              )}
            </div>
          </div>
        </div>

        <div className={`sensor-card temperature ${getTempStatus(sensorData?.temperature)}`}>
          <div className="card-header">
            <FontAwesomeIcon icon={faThermometerHalf} />
            <h3>Temperature</h3>
          </div>
          <div className="card-body">
            <div className="sensor-value">
              <span className="value">
                {sensorData?.temperature != null ? sensorData.temperature.toFixed(1) : "--"}
              </span>
              <span className="unit">°C</span>
            </div>
            <div className="sensor-info">
              <p>Optimal: 15–35°C</p>
            </div>
          </div>
        </div>

        <div className={`sensor-card air-humidity ${getAirStatus(sensorData?.air_humidity)}`}>
          <div className="card-header">
            <FontAwesomeIcon icon={faTint} />
            <h3>Air Humidity</h3>
          </div>
          <div className="card-body">
            <div className="sensor-value">
              <span className="value">
                {sensorData?.air_humidity != null ? sensorData.air_humidity.toFixed(1) : "--"}
              </span>
              <span className="unit">%</span>
            </div>
            <div className="sensor-info">
              <p>Optimal: 30–80%</p>
            </div>
          </div>
        </div>
      </div>

      <div className="system-info">
        <div className="info-card">
          <h3>Last Update</h3>
          <p className="timestamp">
            <FontAwesomeIcon icon={faClock} />
            &nbsp;{formatTimestamp ? formatTimestamp(sensorData?.timestamp) : "--"}
          </p>
        </div>

        <div className="info-card">
          <h3>System Health</h3>
          <div className="health-indicators">
            <div className={`health-item ${isOnline ? "good" : "critical"}`}>
              <span className="health-label">Connection:</span>
              <span className="health-value">{isOnline ? "Connected" : "Disconnected"}</span>
            </div>
            <div className="health-item good">
              <span className="health-label">Database:</span>
              <span className="health-value">Active</span>
            </div>
            <div className={`health-item ${sensorData ? "good" : "warning"}`}>
              <span className="health-label">Sensors:</span>
              <span className="health-value">{sensorData ? "Reading" : "No Data"}</span>
            </div>
          </div>
        </div>

        <div className="info-card">
          <h3>Auto Mode Info</h3>
          <div className="auto-info">
            <p><strong>Trigger:</strong> {threshold}% humidity</p>
            <p><strong>Check Interval:</strong> Every hour</p>
            <p><strong>Schedule:</strong> Every {settings?.scheduled_interval ?? 12} hours</p>
          </div>
        </div>
      </div>
    </div>
  );
}

export default Dashboard;
DASHEOF

echo ""
echo "✅ Both files patched successfully!"
echo ""
echo "Now run the deploy command:"
echo "npx -y @netlify/mcp@latest --site-id 05213c9f-c5bf-4fb1-a8b8-33a6529cb964 --proxy-path \"https://netlify-mcp.netlify.app/proxy/eyJhbGciOiJkaXIiLCJlbmMiOiJBMjU2R0NNIn0..m_M1dMZji8sCbdGe.-PqX-VFpmNtnhQlFfqnHRlQJo1HP5110-iJEzfQMUix9diEFMMjCbNCb4nmuFPmZmBrcVZnWclLFQaDE_vKFUHyVJ2pTZBl-G3h7E1E7c9HdcyIDUm2a4EijRYWcXfvqTVvcjeHEvOsSnCj8BTAYCfYUU6g4JT9OSvAAPJIzq2sCX9dVg5_uK7EYIYNDDg4FlGnLjmATBJLpQZelCt78Vbg1TK5xQXk1E9S-KoWq7oXwFciOTAzAl2Zdydn-jEqqXtFSAU-sK4B-rW7AzAXwG6DTqJ4T1KuXuu4GJASNlRYW896WrMY0ymF9ysPzlKLi7IUqGWyGYxu5GnPX3f7nnKBHrLTq8XS71SDABw0AwekKEz_wgg._C5QNko_poIDOOnUTwVmZw\""
