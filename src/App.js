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
