# SolarNexus ☀️

> AI-powered solar energy management platform for monitoring PV performance, detecting energy losses, verifying billing, and forecasting future energy shortages.

## Overview

SolarNexus uses three AI agents:

1. **Performance Agent** — monitors PV performance, detects anomalies, identifies likely causes such as weather, soiling, shading, clipping, or faults, calculates losses, and recommends actions.
2. **Advocate Agent** — analyzes solar export and billing records, detects possible under-crediting, calculates financial impact, and explains discrepancies.
3. **Forecast & Optimization Agent** — forecasts the next 7 days of solar generation, compares it with historical consumption, detects shortage/surplus risk, and recommends actions.

The application uses a **Flutter frontend**, **Python FastAPI backend**, and **Supabase** for database/authentication/storage.

---

## Architecture

```text
Flutter
   │ HTTPS / JSON
   ▼
FastAPI
   │
   ├── Performance Agent
   │      ├── pvlib / physics baseline
   │      ├── Isolation Forest
   │      └── Random Forest
   │
   ├── Advocate Agent
   │      ├── Billing rules
   │      └── Optional LLM
   │
   └── Forecast Agent
          ├── Open-Meteo
          ├── XGBoost
          └── Optimization rules
   │
   ├── Supabase PostgreSQL
   ├── Supabase Auth
   └── Supabase Storage
```

## Technology Stack

### Frontend

- Flutter / Dart
- Dio
- Riverpod
- fl_chart
- Flutter Localization
- intl
- Geolocator
- shared_preferences
- supabase_flutter

### Backend

- Python
- FastAPI
- Uvicorn
- Pydantic
- httpx
- Pandas
- NumPy
- scikit-learn
- XGBoost
- pvlib
- joblib
- Supabase Python client
- Optional OpenAI-compatible LLM client

### Database

- Supabase
- PostgreSQL
- Supabase Authentication
- Supabase Storage

### External Data

- Open-Meteo
- NREL PVDAQ / synthetic PV data
- User generation telemetry
- User consumption data
- Billing/export records

---

# Agent 1 — Performance Agent

## Objective

Determine whether the solar system is performing normally, identify likely causes of abnormal generation, calculate losses, and recommend corrective action.

### Inputs

```text
Actual AC Power
DC Power
System Capacity
GHI / Solar Irradiance
Cloud Cover
Temperature
Module Temperature
Voltage
Current
Timestamp
```

### Derived Features

```text
Expected Power
Performance Ratio
Power Loss
Power Loss %
Rolling Performance Ratio
Hour of Day
Day of Week
```

### Models

| Component | Technology | Purpose |
|---|---|---|
| Expected output | pvlib + physics/rules | Estimate expected PV generation |
| Anomaly detection | Isolation Forest | Detect abnormal behavior |
| Cause classification | Random Forest | Classify likely cause |
| Loss calculation | Python | Calculate kWh/INR loss |
| Recommendation | Rule engine | Recommend action |

### Flow

```text
PV telemetry + weather
        ↓
Expected power / PR
        ↓
Isolation Forest
        ↓
Normal / anomaly
        ↓
If anomaly → weather + pattern analysis
        ↓
Random Forest
        ↓
Cause + confidence
        ↓
Energy/financial loss
        ↓
Recommendation
```

---

# Agent 2 — Advocate Agent

## Objective

Verify whether exported solar energy has been correctly credited in billing/net-metering records.

### Inputs

```text
Exported Energy
Credited Energy
Tariff
Billing Period
Expected Credit
Actual Credit
```

### Model Strategy

No ML model is required for the MVP.

Use:

- Deterministic billing calculations
- Rules for discrepancy detection
- Optional LLM for explanation or dispute drafting

```text
Billing/export records
        ↓
Normalize data
        ↓
Calculate expected credit
        ↓
Compare actual vs expected
        ↓
Discrepancy?
   ┌────┴────┐
  No         Yes
  ↓           ↓
Verified   Calculate loss
              ↓
        Explain/draft
```

---

# Agent 3 — Forecast & Optimization Agent

## Objective

Predict future solar generation and determine whether the user may experience an energy shortage.

### Inputs

```text
7-day weather forecast
Historical solar generation
Historical consumption
System capacity
Performance Ratio
Battery capacity
```

### Features

```text
GHI
Cloud Cover
Rain Probability
Temperature
Daylight Duration
System Capacity
Performance Ratio
7-day generation average
28-day generation average
7-day consumption average
28-day consumption average
Day of year
Month
Day of week
```

### Model

**XGBoost Regressor**

```text
Weather + historical data
        ↓
Feature engineering
        ↓
XGBoost
        ↓
Daily generation prediction
        ↓
7-day total
        ↓
Compare with consumption
        ↓
Shortage / surplus
        ↓
Recommendation
```

### Severity

```text
Shortfall <= 10 kWh  → INFO
10–20 kWh             → WARNING
> 20 kWh              → CRITICAL
```

These thresholds are application rules, not ML predictions.

---

# Weather API

SolarNexus uses **Open-Meteo** from the FastAPI backend.

Recommended variables:

```text
temperature_2m
cloud_cover
precipitation_probability
weather_code
shortwave_radiation
direct_radiation
diffuse_radiation
direct_normal_irradiance
sunshine_duration
```

### Architecture

Do **not** call Open-Meteo directly from Flutter.

```text
Flutter
   ↓
FastAPI
   ↓
WeatherService
   ↓
Open-Meteo
```

Example request:

```text
https://api.open-meteo.com/v1/forecast
?latitude=13.0827
&longitude=80.2707
&hourly=temperature_2m,cloud_cover,precipitation_probability,weather_code,shortwave_radiation
&forecast_days=7
&timezone=auto
```

---

# Backend Structure

```text
backend/
├── app/
│   ├── main.py
│   ├── api/
│   │   ├── dashboard.py
│   │   ├── performance.py
│   │   ├── advocate.py
│   │   ├── forecast.py
│   │   ├── alerts.py
│   │   └── reports.py
│   ├── agents/
│   │   ├── performance_agent.py
│   │   ├── advocate_agent.py
│   │   └── forecast_agent.py
│   ├── ml/
│   │   └── models/
│   │       ├── isolation_forest.joblib
│   │       ├── performance_random_forest.joblib
│   │       └── forecast_xgboost.joblib
│   ├── services/
│   │   ├── weather_service.py
│   │   ├── solar_service.py
│   │   ├── billing_service.py
│   │   └── llm_service.py
│   └── schemas/
│       ├── performance.py
│       ├── advocate.py
│       └── forecast.py
├── data/
├── requirements.txt
└── .env
```

# Frontend Structure

```text
frontend/
├── lib/
│   ├── main.dart
│   ├── screens/
│   │   ├── dashboard.dart
│   │   ├── performance.dart
│   │   ├── advocate.dart
│   │   ├── forecast.dart
│   │   └── settings.dart
│   ├── widgets/
│   ├── services/
│   │   ├── api_service.dart
│   │   ├── auth_service.dart
│   │   └── location_service.dart
│   ├── providers/
│   └── l10n/
│       ├── app_en.arb
│       └── app_ta.arb
└── pubspec.yaml
```

---

# API Contract

All APIs are versioned under:

```text
/api/v1/
```

| Endpoint | Method | Purpose |
|---|---|---|
| `/api/v1/dashboard` | GET | Dashboard summary |
| `/api/v1/performance/current` | GET | Current performance |
| `/api/v1/performance/history` | GET | Performance history |
| `/api/v1/performance/analyze` | POST | Analyze telemetry |
| `/api/v1/forecast/7day` | GET | 7-day forecast |
| `/api/v1/forecast/history` | GET | Forecast history |
| `/api/v1/advocate/current` | GET | Latest billing analysis |
| `/api/v1/advocate/analyze` | POST | Analyze billing |
| `/api/v1/alerts` | GET | User alerts |
| `/api/v1/reports/weekly` | GET | Weekly report |
| `/api/v1/reports/monthly` | GET | Monthly report |

## Performance Response

```json
{
  "agent_type": "performance",
  "status": "warning",
  "cause": "soiling",
  "confidence": 0.84,
  "performance_score": 78,
  "actual_power_kw": 2.31,
  "expected_power_kw": 2.78,
  "performance_ratio": 0.83,
  "energy_loss_kwh": 3.4,
  "financial_loss_inr": 22.10,
  "recommendation_code": "CLEAN_PANELS"
}
```

## Forecast Response

```json
{
  "agent_type": "forecast",
  "severity": "warning",
  "predicted_generation_kwh": 40.0,
  "historical_consumption_kwh": 75.0,
  "shortfall_kwh": 35.0,
  "battery_capacity_kwh": 5.0,
  "forecast_period_days": 7,
  "recommendation_code": "REDUCE_USAGE_AND_PREPARE_BACKUP"
}
```

## Advocate Response

```json
{
  "agent_type": "advocate",
  "status": "discrepancy",
  "exported_kwh": 120.0,
  "credited_kwh": 105.0,
  "expected_credit_kwh": 120.0,
  "difference_kwh": 15.0,
  "financial_impact_inr": 97.50,
  "recommendation_code": "REVIEW_BILL"
}
```

---

# Shared Recommendation Codes

Frontend should render UI based on stable codes rather than parsing natural-language text.

```text
CLEAN_PANELS
CHECK_SHADING
CHECK_INVERTER
MONITOR
PREPARE_BACKUP
REDUCE_USAGE
REVIEW_BILL
```

---

# Database

Recommended Supabase tables:

```text
profiles
solar_systems
pv_readings
weather_cache
performance_results
billing_records
advocate_results
energy_forecasts
alerts
agent_reports
```

### Important Boundary

```text
Flutter → FastAPI → Agents / Database
```

Frontend should not depend directly on raw agent-result table schemas.

---

# Environment Variables

## Backend

```env
SUPABASE_URL=
SUPABASE_SERVICE_ROLE_KEY=

WEATHER_BASE_URL=https://api.open-meteo.com

MODEL_DIR=./app/ml/models

DEFAULT_TARIFF_INR=6.50

OPENAI_API_KEY=
```

## Flutter

```env
API_BASE_URL=
SUPABASE_URL=
SUPABASE_ANON_KEY=
```

Never place the Supabase service-role key or private LLM keys inside Flutter.

---

# Installation

## Backend

```bash
python -m venv .venv
```

Windows:

```bash
.venv\Scriptsctivate
```

Linux/macOS:

```bash
source .venv/bin/activate
```

Install:

```bash
pip install -r requirements.txt
```

Run:

```bash
uvicorn app.main:app --reload
```

API documentation:

```text
http://localhost:8000/docs
```

## Flutter

```bash
flutter pub get
flutter run
```

Configure `API_BASE_URL` to point to the FastAPI backend.

---

# ML Model Workflow

Models are trained offline and saved as `.joblib` artifacts.

## Performance

```text
PV data
 ↓
Feature engineering
 ↓
Isolation Forest
 ↓
Anomaly
 ↓
Random Forest
 ↓
Cause
```

## Forecast

```text
Historical generation
+
Historical consumption
+
Weather forecast
 ↓
XGBoost
 ↓
7-day prediction
 ↓
Shortage/surplus
```

FastAPI performs inference using saved models. It should not retrain models for every request.

---

# Development Workflow

Frontend and backend use a **contract-first API approach**.

```text
                 API CONTRACT
                      │
          ┌───────────┴───────────┐
          ▼                       ▼
     Frontend Team           Backend Team
          │                       │
      Flutter UI             FastAPI
          │                       │
      Mock JSON              Real Agents
          │                       │
          └───────────┬───────────┘
                      ▼
                  Integration
```

## Mock Mode

The backend should support:

```env
APP_MODE=mock
```

The mock endpoints must return the same JSON structures as production. This allows the frontend developer to complete the UI before the ML models are finished.

---

# Git Workflow

Recommended branches:

```text
main
├── feature/frontend-dashboard
├── feature/frontend-performance
├── feature/frontend-forecast
├── feature/backend-api
├── feature/agent1-performance
├── feature/agent2-advocate
├── feature/agent3-forecast
└── feature/database
```

Rules:

1. Do not modify another team's module without agreement.
2. Database changes must use migrations.
3. API changes must be communicated before merging.
4. Do not rename JSON fields without updating the contract.
5. Do not silently change units.
6. Frontend must not depend on ML internals.
7. Agent internals can change as long as the external API contract remains compatible.

---

# Security

- Never expose Supabase service-role keys to Flutter.
- Never commit `.env` files containing secrets.
- Use Supabase Row Level Security where appropriate.
- Validate API requests with Pydantic.
- Authenticate API requests.
- Keep LLM API keys on the backend.
- Do not expose model files publicly.
- Do not return internal exception stack traces.

Recommended `.gitignore`:

```gitignore
.env
.venv/
__pycache__/
*.pyc
*.joblib
```

---

# SDG Alignment

### SDG 7 — Affordable and Clean Energy

Primary SDG. SolarNexus improves the utilization and management of renewable solar energy.

### SDG 12 — Responsible Consumption and Production

Encourages efficient electricity consumption based on predicted solar availability.

### SDG 13 — Climate Action

Supports better utilization of renewable energy and reduced dependence on carbon-intensive electricity.

---

# Hackathon Demo Flow

```text
User Login
   ↓
Dashboard
   ↓
Performance Agent
   ↓
Detect anomaly
   ↓
Check weather + pattern
   ↓
Identify cause
   ↓
Calculate energy/financial loss
   ↓
Forecast Agent
   ↓
Predict next 7 days
   ↓
Compare generation vs consumption
   ↓
Detect shortage
   ↓
Recommend action
   ↓
Advocate Agent
   ↓
Check billing/export
   ↓
Show complete solar-energy report
```

---

# Team Integration Rule

The most important boundary is:

```text
Flutter
   ↓
FastAPI
   ↓
Agents + Services
   ↓
Database / External APIs
```

**Frontend developers should depend only on FastAPI contracts.**

**Backend developers can change internal ML models, feature engineering, and database implementation without requiring frontend changes.**

This allows frontend, backend, ML, and database developers to work in parallel while minimizing integration conflicts.

---

## License

Hackathon project.

## Contributors

SolarNexus Development Team
