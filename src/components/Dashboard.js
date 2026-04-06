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
